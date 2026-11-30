// CHANGES dev test data: arrangement "Bill to MBPayer Parent 100%" (one 100% line to the parent payer), Active
String log = '';
Id payer = '001hm00000BlNiqAAF';
BillingAccount ba = [SELECT Id FROM BillingAccount WHERE AccountId = :payer LIMIT 1];
List<BillingArrangement> ex = [SELECT Id, Status FROM BillingArrangement WHERE Name = 'Bill to MBPayer Parent 100%' LIMIT 1];
BillingArrangement a;
if (ex.isEmpty()) { a = new BillingArrangement(Name = 'Bill to MBPayer Parent 100%', Status = 'Draft', ShouldBillRemainderToAccount = false); insert a; } else a = ex[0];
if ([SELECT COUNT() FROM BillingArrangementLine WHERE BillingArrangementId = :a.Id] == 0)
  try { insert new BillingArrangementLine(BillingArrangementId = a.Id, AccountId = payer, BillingAccountId = ba.Id, BillingPercentage = 100); log += 'line ok; '; } catch (Exception e) { log += 'line ERR ' + e.getMessage().left(200) + '; '; }
if (a.Status != 'Active') try { update new BillingArrangement(Id = a.Id, Status = 'Active'); log += 'active; '; } catch (Exception e) { log += 'activate ERR ' + e.getMessage().left(200) + '; '; }
System.debug(LoggingLevel.ERROR, 'BAR ' + log + 'id ' + a.Id);
