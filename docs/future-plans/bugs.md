# Bugs to handle later

## Testing a message without a sender says Allowed when an allow filter matches phone numbers

Filter Tester and Siri's "check a message" fill in a made-up 12-digit sender when none is given (`MessageEvaluationManager.bodyOnlySender()`). It picks the first stand-in that comes out allowed, and an allow-filter match counts as allowed. With an allow filter like `^\+?[0-9]{7,15}$`, the stand-in is allowed before the message text is checked: "Get a quick loan" with no sender says Allowed, with sender "Shop" it says Junk.

Real messages always have a sender, so skipping sender checks for an empty sender was rejected (2026-12-20). Options left:

1. Pick a stand-in sender that no filter or rule reacts to at all (result `.noMatch`), not merely one that ends up allowed. Only the line choosing the sender changes. Claude's recommendation.
2. Make the sender required in Filter Tester, and have Siri ask for one.

Found by Filter Tester's regression test; meanwhile that test checks the blank-sender path with the Links rule, which looks only at the message.

## Block List can stop responding after typing on a Mac keyboard

Seen twice on the iPhone 18 Pro simulator (2026-12-22): after a letter typed on the Mac keyboard in a row, Return and taps did nothing until leaving the screen. Not reproduced since, by tests or by hand, on 4.0.6 or the rewrite. If it happens again, leave the app stuck and inspect it.
