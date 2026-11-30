// Read-only in effect: tries to activate each Draft usage grant inside a savepoint and rolls back, to show why it stays Draft
for (ProductUsageGrant g : [SELECT Id, ProductUsageGrantNum, Status FROM ProductUsageGrant WHERE Status = 'Draft']) {
  Savepoint sp = Database.setSavepoint();
  String r;
  try { update new ProductUsageGrant(Id = g.Id, Status = 'Active'); r = 'would activate OK'; } catch (Exception e) { r = 'ERR ' + e.getMessage().left(300); }
  Database.rollback(sp);
  System.debug(LoggingLevel.ERROR, 'GRT ' + g.ProductUsageGrantNum + ': ' + r);
}
