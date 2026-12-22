//
//  ProbeLogWriter.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 23/12/2026.
//

#if DEBUG
import OSLog

struct ProbeLogWriter: LogWriter {

    func write(_ text: String, level: OSLogType, source: String) {
        self.systemWriter.write(text, level: level, source: source)
        guard level == .error || level == .fault else { return }
        RegressionProbe.recordFromAnyThread(.loggedError, subject: source, change: 1)
    }


    //MARK: - Private -
    private let systemWriter = SystemLogWriter()
}
#endif // DEBUG
