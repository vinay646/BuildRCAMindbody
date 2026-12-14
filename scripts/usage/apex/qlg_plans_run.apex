// CHANGES QA (test quote): call MbAddLocationPlans like the flow does; QUOTE_ID / PLANS replaced by the script
MbAddLocationPlans.Result r = MbAddLocationPlans.run('QUOTE_ID', new List<String>{ PLANS });
System.debug(LoggingLevel.ERROR, 'RESULT ' + r.success + ' | ' + r.addedCount + ' | ' + r.message);
