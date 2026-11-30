// CHANGES dev test data: posts draft invoice DOC-000000011
Invoice i = [SELECT Id, Status FROM Invoice WHERE DocumentNumber = 'DOC-000000011'];
String r; try { update new Invoice(Id = i.Id, Status = 'Posted'); r = 'posted'; } catch (Exception e) { r = 'ERR ' + e.getMessage().left(250); }
System.debug(LoggingLevel.ERROR, 'BAR post ' + r);
