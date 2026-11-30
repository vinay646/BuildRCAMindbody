// CHANGES dev test data: completes the two split billing accounts, adds 60/40 lines, activates the arrangement, sets it on the billing schedule group
String log = '';
BillingScheduleGroup g = [SELECT Id, BillingAccountId FROM BillingScheduleGroup WHERE Id = '9Wshm0000004YW9CAM'];
BillingArrangement arr = [SELECT Id, Status FROM BillingArrangement WHERE Name = 'MB Split 60-40' LIMIT 1];
Map<Id, Integer> pct = new Map<Id, Integer>{ g.BillingAccountId => 60, (Id) '001hm00000BlNiqAAF' => 40 };
Id pt = [SELECT Id FROM PaymentTerm LIMIT 1].Id;
List<String> addr = new List<String>();
for (String f : Schema.SObjectType.BillingAccount.fields.getMap().keySet()) if (f.startsWithIgnoreCase('PrimaryBillAddr')) addr.add(f);
log += 'addr fields ' + addr + '; ';
for (Id acc : pct.keySet()) {
  BillingAccount ba = [SELECT Id FROM BillingAccount WHERE AccountId = :acc LIMIT 1];
  Contact c = [SELECT Id FROM Contact WHERE AccountId = :acc LIMIT 1];
  SObject u = new BillingAccount(Id = ba.Id, BillToContactId = c.Id, PaymentTermId = pt);
  for (String f : addr) {
    String k = f.toLowerCase();
    Object v = k.endsWith('street') ? '1 Main St' : k.endsWith('city') ? 'San Luis Obispo' : k.endsWith('statecode') ? 'CA' : k.endsWith('countrycode') ? 'US' : k.endsWith('postalcode') ? '93401' : null;
    if (v != null) try { u.put(f, v); } catch (Exception e) { log += 'skip ' + f + '; '; }
  }
  try { update u; log += 'BA ok ' + acc + '; '; } catch (Exception e) { log += 'BA ERR ' + e.getMessage().left(200) + '; '; }
  if ([SELECT COUNT() FROM BillingArrangementLine WHERE BillingArrangementId = :arr.Id AND AccountId = :acc] == 0)
    try { insert new BillingArrangementLine(BillingArrangementId = arr.Id, AccountId = acc, BillingAccountId = ba.Id, BillingPercentage = pct.get(acc)); log += 'line ' + pct.get(acc) + ' ok; '; }
    catch (Exception e) { log += 'line ERR ' + e.getMessage().left(200) + '; '; }
}
if (arr.Status != 'Active') try { update new BillingArrangement(Id = arr.Id, Status = 'Active'); log += 'active; '; } catch (Exception e) { log += 'activate ERR ' + e.getMessage().left(200) + '; '; }
try { update new BillingScheduleGroup(Id = g.Id, BillingArrangementId = arr.Id); log += 'on BSG; '; } catch (Exception e) { log += 'BSG ERR ' + e.getMessage().left(200) + '; '; }
BillingArrangement a2 = [SELECT Status, RemainderBillingPercentage, VersionNumber FROM BillingArrangement WHERE Id = :arr.Id];
log += 'ARR ' + a2.Status + ' remainder ' + a2.RemainderBillingPercentage + ' v' + a2.VersionNumber;
System.debug(LoggingLevel.ERROR, 'BAR ' + log);
