// CHANGES dev test data: sets the arrangement named in the first line on billing schedule group 9Wshm0000004YW9CAM (blank name = clear)
String name = 'ARRNAME';
Id arr = String.isBlank(name) ? null : [SELECT Id FROM BillingArrangement WHERE Name = :name LIMIT 1].Id;
String r;
try { update new BillingScheduleGroup(Id = '9Wshm0000004YW9CAM', BillingArrangementId = arr); r = 'ok'; } catch (Exception e) { r = 'ERR ' + e.getMessage().left(250); }
System.debug(LoggingLevel.ERROR, 'BAR set [' + name + '] ' + r);
