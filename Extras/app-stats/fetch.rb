#!/usr/bin/env ruby
# Downloads App Store Connect sales and analytics reports into Extras/local/app-stats/raw/
# and writes the dashboard's CSV files into Extras/local/app-stats/out/.
# Only reads from App Store Connect. Run from anywhere: ruby Extras/app-stats/fetch.rb

require "openssl"
require "base64"
require "json"
require "net/http"
require "uri"
require "zlib"
require "date"
require "csv"
require "fileutils"

ROOT = File.expand_path("../local/app-stats", __dir__)
RAW = File.join(ROOT, "raw")
OUT = File.join(ROOT, "out")
CONFIG = JSON.parse(File.read(File.join(ROOT, "config.json")))
API = "https://api.appstoreconnect.apple.com"
FIRST_YEAR = 2022
MONTHLY_REPORTS_KEPT = 13
DAILY_REPORTS_KEPT = 366
DAYS_UNTIL_DAILY_IS_FINAL = 3
PARALLEL_DOWNLOADS = 8
TIP_SKU_PREFIX = "com.grizz.apps.simplyfiltersms.tip."
METRICS = %i[new_downloads redownloads updates tips tip_usd].freeze
UNIT_METRICS = {
  "1" => :new_downloads, "1F" => :new_downloads, "1T" => :new_downloads, "F1" => :new_downloads,
  "3" => :redownloads, "3F" => :redownloads, "3T" => :redownloads, "F3" => :redownloads,
  "7" => :updates, "7F" => :updates, "7T" => :updates, "F7" => :updates
}.freeze
ANALYTICS_REPORTS = [
  "App Store Discovery and Engagement Standard",
  "App Downloads Standard",
  "App Store Installation and Deletion Standard",
  "App Sessions Standard",
  "App Crashes"
].freeze


#MARK: - API -

def base64url(data)
  return Base64.urlsafe_encode64(data, padding: false)
end

def token
  key_path = File.expand_path("~/.appstoreconnect/private_keys/AuthKey_#{CONFIG["key_id"]}.p8")
  key = OpenSSL::PKey::EC.new(File.read(key_path))
  now = Time.now.to_i
  header = base64url({ alg: "ES256", kid: CONFIG["key_id"], typ: "JWT" }.to_json)
  payload = base64url({ iss: CONFIG["issuer_id"], iat: now, exp: now + 1100, aud: "appstoreconnect-v1" }.to_json)
  der = key.sign(OpenSSL::Digest::SHA256.new, "#{header}.#{payload}")
  integers = OpenSSL::ASN1.decode(der).value
  signature = integers.map { |integer| integer.value.to_s(2).rjust(32, "\x00")[-32..] }.join
  return "#{header}.#{payload}.#{base64url(signature)}"
end

def http_get(url, authorized: true)
  uri = URI(url)
  request = Net::HTTP::Get.new(uri)
  request["Authorization"] = "Bearer #{token}" if authorized
  response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(request) }
  return response
end

def api_all(path)
  items = []
  url = API + path
  while url
    response = http_get(url)
    raise "GET #{url} failed: HTTP #{response.code} #{response.body[0, 300]}" unless response.code == "200"
    page = JSON.parse(response.body)
    items.concat(page["data"])
    url = page.dig("links", "next")
  end
  return items
end

def in_parallel(items, &block)
  queue = Queue.new
  items.each { |item| queue << item }
  workers = Array.new(PARALLEL_DOWNLOADS) do
    Thread.new do
      loop do
        item = queue.pop(true) rescue break
        block.call(item)
      end
    end
  end
  workers.each(&:join)
end

def gunzip(body)
  return Zlib.gunzip(body).force_encoding("UTF-8")
end


#MARK: - Sales reports -

def report_path(frequency, date, extension)
  return File.join(RAW, "sales", frequency.downcase, "#{date}.#{extension}")
end

def report_is_final_when_missing(frequency, date, code)
  return true if code == "410"
  return false unless frequency == "DAILY"
  return Date.parse(date) < Date.today - DAYS_UNTIL_DAILY_IS_FINAL
end

def sales_report(frequency, date)
  path = report_path(frequency, date, "tsv")
  missing_marker = report_path(frequency, date, "none")
  return if File.exist?(path) || File.exist?(missing_marker)

  query = [
    "filter[vendorNumber]=#{CONFIG["vendor_number"]}",
    "filter[frequency]=#{frequency}",
    "filter[reportType]=SALES",
    "filter[reportSubType]=SUMMARY",
    "filter[reportDate]=#{date}",
    "filter[version]=1_0"
  ].join("&")
  response = http_get("#{API}/v1/salesReports?#{query}")
  FileUtils.mkdir_p(File.dirname(path))
  case response.code
  when "200"
    File.write(path, gunzip(response.body))
    puts "sales: downloaded #{frequency.downcase} #{date}"
  when "404", "410"
    File.write(missing_marker, "") if report_is_final_when_missing(frequency, date, response.code)
  else
    raise "sales #{frequency} #{date} failed: HTTP #{response.code} #{response.body[0, 300]}"
  end
end

def cached_reports(frequency)
  paths = Dir.glob(File.join(RAW, "sales", frequency.downcase, "*.tsv"))
  return paths.to_h { |path| [File.basename(path, ".tsv"), path] }
end

def download_sales(today)
  this_month = Date.new(today.year, today.month, 1)
  (FIRST_YEAR...today.year).each { |year| sales_report("YEARLY", year.to_s) }
  (1..MONTHLY_REPORTS_KEPT).each { |back| sales_report("MONTHLY", (this_month << back).strftime("%Y-%m")) }
  days = ((today - DAILY_REPORTS_KEPT)...today).map(&:iso8601)
  in_parallel(days) { |day| sales_report("DAILY", day) }
  return { yearly: cached_reports("YEARLY"), monthly: cached_reports("MONTHLY"), daily: cached_reports("DAILY") }
end

def sales_rows(path)
  rows = CSV.read(path, col_sep: "\t", headers: true, quote_char: "\u0000")
  return rows.select { |row| row["Provider"] == "APPLE" }
end

def last_date(rows)
  dates = rows.map { |row| Date.strptime(row["End Date"], "%m/%d/%Y") }
  return dates.max
end


#MARK: - Exchange rates -

def usd_rates(date)
  path = File.join(RAW, "rates", "#{date.iso8601}.json")
  unless File.exist?(path)
    urls = [
      "https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@#{date.iso8601}/v1/currencies/usd.json",
      "https://#{date.iso8601}.currency-api.pages.dev/v1/currencies/usd.json"
    ]
    body = nil
    urls.each do |url|
      response = http_get(url, authorized: false)
      if response.code == "200"
        body = response.body
        break
      end
    end
    raise "no exchange rates for #{date}" unless body
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, body)
  end
  return JSON.parse(File.read(path))["usd"]
end

def usd(amount, currency, rate_date)
  return amount if currency == "USD"
  rate = usd_rates(rate_date)[currency.downcase]
  raise "no USD rate for #{currency}" unless rate
  return amount / rate
end


#MARK: - Summaries -

def empty_values
  return METRICS.to_h { |metric| [metric, 0] }
end

def empty_summary
  return { totals: empty_values, breakdown: Hash.new { |hash, key| hash[key] = empty_values } }
end

def device_name(device)
  name = device.to_s.strip
  return name.empty? ? "Other" : name
end

def row_values(row, rate_date)
  values = empty_values
  units = row["Units"].to_i
  metric = UNIT_METRICS[row["Product Type Identifier"]]
  if metric
    values[metric] = units
  elsif row["SKU"].start_with?(TIP_SKU_PREFIX)
    values[:tips] = units
    values[:tip_usd] = usd(row["Developer Proceeds"].to_f * units, row["Currency of Proceeds"], rate_date)
  end
  return values
end

def row_dimensions(row)
  dimensions = { "country" => row["Country Code"], "device" => device_name(row["Device"]) }
  version = row["Version"].to_s.strip
  dimensions["version"] = version unless version.empty?
  dimensions["tip"] = row["SKU"].delete_prefix(TIP_SKU_PREFIX).capitalize if row["SKU"].start_with?(TIP_SKU_PREFIX)
  return dimensions
end

def add_values(target, values)
  METRICS.each { |metric| target[metric] += values[metric] }
end

def summarize(rows, rate_date)
  summary = empty_summary
  rows.each do |row|
    values = row_values(row, rate_date)
    next if values.values.all?(&:zero?)
    add_values(summary[:totals], values)
    row_dimensions(row).each { |dimension, key| add_values(summary[:breakdown][[dimension, key]], values) }
  end
  return summary
end

def merge(summaries)
  merged = empty_summary
  summaries.each do |summary|
    add_values(merged[:totals], summary[:totals])
    summary[:breakdown].each { |key, values| add_values(merged[:breakdown][key], values) }
  end
  return merged
end

def month_end(month)
  return Date.strptime("#{month}-01", "%Y-%m-%d").next_month.prev_day
end

def build_periods(reports)
  days = reports[:daily].sort.to_h do |day, path|
    [day, { summary: summarize(sales_rows(path), Date.parse(day)), through: nil }]
  end

  months = reports[:monthly].sort.to_h do |month, path|
    rows = sales_rows(path)
    [month, { summary: summarize(rows, last_date(rows)), through: nil }]
  end
  latest_monthly = months.keys.max
  days.keys.group_by { |day| day[0, 7] }.each do |month, month_days|
    next if latest_monthly && month <= latest_monthly
    month_complete = Date.parse(month_days.max) == month_end(month)
    through = month_complete ? nil : month_days.max
    months[month] = { summary: merge(month_days.map { |day| days[day][:summary] }), through: through }
  end

  years = reports[:yearly].sort.to_h do |year, path|
    [year, { summary: summarize(sales_rows(path), Date.new(year.to_i, 12, 31)), through: nil }]
  end
  months.keys.group_by { |month| month[0, 4] }.each do |year, year_months|
    next if years.key?(year)
    last_month = year_months.max
    through = months[last_month][:through] || month_end(last_month).iso8601
    through = nil if through == "#{year}-12-31"
    years[year] = { summary: merge(year_months.map { |month| months[month][:summary] }), through: through }
  end

  return { "day" => days, "month" => months.sort.to_h, "year" => years.sort.to_h }
end

def formatted(values)
  return METRICS.map { |metric| metric == :tip_usd ? format("%.2f", values[metric]) : values[metric] }
end

def write_csv(name, header, rows)
  FileUtils.mkdir_p(OUT)
  CSV.open(File.join(OUT, name), "w") do |csv|
    csv << header
    rows.each { |row| csv << row }
  end
  puts "out: #{name} (#{rows.count} rows)"
end

def write_sales_summary(reports)
  totals = []
  breakdown = []
  build_periods(reports).each do |grain, periods|
    periods.each do |period, entry|
      summary = entry[:summary]
      totals << [grain, period, entry[:through], *formatted(summary[:totals])]
      summary[:breakdown].sort.each do |(dimension, key), values|
        breakdown << [grain, period, dimension, key, *formatted(values)]
      end
    end
  end
  write_csv("totals.csv", %w[grain period through] + METRICS.map(&:to_s), totals)
  write_csv("breakdown.csv", %w[grain period dimension key] + METRICS.map(&:to_s), breakdown)
  write_local_preview_data
end

def write_local_preview_data
  files = %w[totals breakdown].to_h { |name| [name, File.read(File.join(OUT, "#{name}.csv"))] }
  File.write(File.join(__dir__, "data.js"), "window.APP_STATS_DATA = #{JSON.generate(files)};\n")
  puts "out: Extras/app-stats/data.js (git-ignored, for opening dashboard.html locally)"
end


#MARK: - Analytics reports -

def download_analytics
  downloaded = 0
  CONFIG["analytics_request_ids"].each do |request_id|
    reports = api_all("/v1/analyticsReportRequests/#{request_id}/reports?limit=200")
    reports.select { |report| ANALYTICS_REPORTS.include?(report.dig("attributes", "name")) }.each do |report|
      name = report.dig("attributes", "name")
      folder = File.join(RAW, "analytics", name.downcase.gsub(/[^a-z0-9]+/, "-"))
      instances = api_all("/v1/analyticsReports/#{report["id"]}/instances?limit=200")
      instances.each do |instance|
        granularity = instance.dig("attributes", "granularity")
        date = instance.dig("attributes", "processingDate")
        segments = api_all("/v1/analyticsReportInstances/#{instance["id"]}/segments?limit=200")
        segments.each_with_index do |segment, index|
          path = File.join(folder, "#{granularity.downcase}-#{date}-#{instance["id"]}-#{index}.tsv")
          next if File.exist?(path)
          response = http_get(segment.dig("attributes", "url"), authorized: false)
          raise "analytics segment for #{name} #{date} failed: HTTP #{response.code}" unless response.code == "200"
          FileUtils.mkdir_p(folder)
          File.write(path, gunzip(response.body))
          downloaded += 1
        end
      end
    end
  end
  files = Dir.glob(File.join(RAW, "analytics", "*", "*.tsv")).count
  puts "analytics: downloaded #{downloaded} new files, #{files} in all"
end


#MARK: - Main -

reports = download_sales(Date.today)
write_sales_summary(reports)
download_analytics
