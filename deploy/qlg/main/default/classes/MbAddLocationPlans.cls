/**
 * Add Locations (MB Quote Add Locations flow): puts the plan the rep chose for each location into that location's quote
 * line group. Lines go in through Place Sales Transaction with the default configuration, so the bundle's included
 * features, pricing and the configuration rules run exactly as when the rep adds the plan with Browse Catalogs.
 *
 * Input: the quote and a list of "<location account id>:<plan product code>" (MB-STR, MB-ACC, MB-ULT, MB-ENT).
 * A location whose group already has a plan is skipped. All plans go in one call.
 */
public inherited sharing class MbAddLocationPlans {
    public static final Map<String, String> PLAN_NAMES = new Map<String, String>{
        'MB-STR' => 'Starter', 'MB-ACC' => 'Accelerate', 'MB-ULT' => 'Ultimate', 'MB-ENT' => 'Enterprise'
    };

    public class Request {
        @InvocableVariable(label='Quote Id' required=true)
        public String quoteId;
        @InvocableVariable(label='Location plans (accountId:productCode)')
        public List<String> locationPlans;
    }

    public class Result {
        @InvocableVariable(label='Success')
        public Boolean success = true;
        @InvocableVariable(label='Message')
        public String message = '';
        @InvocableVariable(label='Plans added')
        public Integer addedCount = 0;
    }

    @InvocableMethod(label='Add plans to location groups' category='Quote'
        description='Adds the chosen plan into each location group of the quote through Place Sales Transaction.')
    public static List<Result> addPlans(List<Request> requests) {
        List<Result> out = new List<Result>();
        for (Request r : requests) {
            Result res;
            try {
                res = run(r.quoteId, r.locationPlans);
            } catch (Exception e) {
                res = new Result();
                res.success = false;
                res.message = 'Plans were not added: ' + e.getMessage();
            }
            out.add(res);
        }
        return out;
    }

    public static Result run(String quoteId, List<String> locationPlans) {
        Result res = new Result();
        Map<Id, String> planByLocation = new Map<Id, String>();
        for (String s : locationPlans == null ? new List<String>() : locationPlans) {
            if (String.isBlank(s) || !s.contains(':')) continue;
            String code = s.substringAfter(':').trim();
            if (PLAN_NAMES.containsKey(code)) planByLocation.put(Id.valueOf(s.substringBefore(':').trim()), code);
        }
        if (planByLocation.isEmpty()) {
            res.message = 'No plans chosen. Add products with the group\'s Browse Catalogs action.';
            return res;
        }
        Quote q = [SELECT Id, Pricebook2Id, CurrencyIsoCode, RLM_TermMonths__c FROM Quote WHERE Id = :quoteId];
        if (q.RLM_TermMonths__c == null) {
            res.success = false;
            res.message = 'Set Term (Months) on the quote, then run Add Locations again for these locations to add their plans.';
            return res;
        }
        String frequency = quoteBillingFrequency(q.Id);
        Date startDate = quoteStartDate(q.Id);
        Integer term = q.RLM_TermMonths__c.intValue();
        Date endDate = startDate.addMonths(term).addDays(-1);

        Map<Id, QuoteLineGroup> groupByLocation = new Map<Id, QuoteLineGroup>();
        for (QuoteLineGroup g : [SELECT Id, Name, Location_Account__c FROM QuoteLineGroup
                WHERE QuoteId = :q.Id AND Location_Account__c IN :planByLocation.keySet() ORDER BY SortOrder]) {
            if (!groupByLocation.containsKey(g.Location_Account__c)) groupByLocation.put(g.Location_Account__c, g);
        }
        Set<Id> groupsWithPlan = new Set<Id>();
        for (QuoteLineItem l : [SELECT QuoteLineGroupId FROM QuoteLineItem
                WHERE QuoteId = :q.Id AND QuoteLineGroupId != null AND Product2.ProductCode IN :PLAN_NAMES.keySet()]) {
            groupsWithPlan.add(l.QuoteLineGroupId);
        }
        Map<String, PricebookEntry> pbeByCode = new Map<String, PricebookEntry>();
        for (PricebookEntry e : [SELECT Id, Product2Id, Product2.ProductCode, ProductSellingModel.Name FROM PricebookEntry
                WHERE Pricebook2Id = :q.Pricebook2Id AND CurrencyIsoCode = :q.CurrencyIsoCode AND IsActive = true
                AND Product2.ProductCode IN :new Set<String>(planByLocation.values())]) {
            String code = e.Product2.ProductCode;
            Boolean termMonthly = e.ProductSellingModel != null && e.ProductSellingModel.Name == 'Term Monthly';
            if (!pbeByCode.containsKey(code) || termMonthly) pbeByCode.put(code, e);
        }

        List<String> added = new List<String>();
        List<String> skipped = new List<String>();
        List<RevSalesTrxn.RecordWithReferenceRequest> records = new List<RevSalesTrxn.RecordWithReferenceRequest>{
            new RevSalesTrxn.RecordWithReferenceRequest('refQuote',
                new RevSalesTrxn.RecordResource(Quote.getSObjectType(), 'PATCH', q.Id))
        };
        Integer n = 0;
        for (Id loc : planByLocation.keySet()) {
            String code = planByLocation.get(loc);
            QuoteLineGroup g = groupByLocation.get(loc);
            if (g == null) { skipped.add(loc + ' (no group)'); continue; }
            if (groupsWithPlan.contains(g.Id)) { skipped.add(g.Name + ' (already has a plan)'); continue; }
            PricebookEntry e = pbeByCode.get(code);
            if (e == null) { skipped.add(g.Name + ' (' + PLAN_NAMES.get(code) + ' is not in this price list)'); continue; }
            RevSalesTrxn.RecordResource line = new RevSalesTrxn.RecordResource(QuoteLineItem.getSObjectType(), 'POST');
            line.fieldValues = new Map<String, Object>{
                'QuoteId' => q.Id, 'QuoteLineGroupId' => g.Id, 'Product2Id' => e.Product2Id, 'PricebookEntryId' => e.Id,
                'Quantity' => 1, 'PeriodBoundary' => 'Anniversary', 'BillingFrequency' => frequency,
                'StartDate' => iso(startDate), 'EndDate' => iso(endDate), 'SubscriptionTerm' => term, 'SubscriptionTermUnit' => 'Months'
            };
            records.add(new RevSalesTrxn.RecordWithReferenceRequest('refLine' + (n++), line));
            added.add(PLAN_NAMES.get(code) + ' at ' + g.Name);
        }

        if (n > 0) {
            RevSalesTrxn.ConfigurationOptionsInput config = new RevSalesTrxn.ConfigurationOptionsInput();
            config.addDefaultConfiguration = true;
            config.executeConfigurationRules = true;
            config.validateProductCatalog = true;
            config.validateAmendRenewCancel = true;
            Map<String, Object> r;
            for (Integer attempt = 0; attempt < 2; attempt++) {
                Object response = RevSalesTrxn.PlaceSalesTransactionExecutor.execute(
                    new RevSalesTrxn.GraphRequest('mbAddLocationPlans', records),
                    RevSalesTrxn.PricingPreferenceEnum.FORCE, RevSalesTrxn.ConfigurationExecutionEnum.SYSTEM, config, null);
                r = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(response));
                // a temporary error from the configuration rules service (503) is retried once
                if (r == null || r.get('isSuccess') != false || !errorText(r.get('errorResponse')).contains('503')) break;
            }
            if (r != null && r.get('isSuccess') == false) {
                res.success = false;
                res.message = 'Plans were not added: ' + errorText(r.get('errorResponse'));
                return res;
            }
        }
        res.addedCount = n;
        res.message = (n > 0 ? 'Added ' + String.join(added, ', ') + '.' : 'No plans added.')
            + (skipped.isEmpty() ? '' : ' Skipped: ' + String.join(skipped, ', ') + '.');
        return res;
    }

    /** The quote's billing frequency (Quote.MB_Billing_Frequency__c when that field exists), else Monthly. */
    @TestVisible
    static String quoteBillingFrequency(Id quoteId) {
        if (Schema.SObjectType.Quote.fields.getMap().containsKey('mb_billing_frequency__c')) {
            List<SObject> rows = Database.query('SELECT MB_Billing_Frequency__c FROM Quote WHERE Id = :quoteId');
            Object v = rows.isEmpty() ? null : rows[0].get('MB_Billing_Frequency__c');
            if (v != null && String.isNotBlank(String.valueOf(v))) return String.valueOf(v);
        }
        return 'Monthly';
    }

    /** The quote's start date (the Quote date field labelled Start Date), else today. */
    @TestVisible
    static Date quoteStartDate(Id quoteId) {
        for (Schema.SObjectField f : Schema.SObjectType.Quote.fields.getMap().values()) {
            Schema.DescribeFieldResult d = f.getDescribe();
            if (d.getType() == Schema.DisplayType.DATE && d.getLabel() == 'Start Date') {
                List<SObject> rows = Database.query('SELECT ' + d.getName() + ' FROM Quote WHERE Id = :quoteId');
                Object v = rows.isEmpty() ? null : rows[0].get(d.getName());
                if (v != null) return (Date) v;
            }
        }
        return Date.today();
    }

    static String iso(Date d) {
        return Datetime.newInstanceGmt(d, Time.newInstance(0, 0, 0, 0)).formatGmt('yyyy-MM-dd');
    }

    static String errorText(Object errors) {
        List<String> parts = new List<String>();
        if (errors instanceof List<Object>) {
            for (Object o : (List<Object>) errors) {
                Map<String, Object> m = o instanceof Map<String, Object> ? (Map<String, Object>) o : null;
                parts.add(m != null && m.get('message') != null ? String.valueOf(m.get('message')) : String.valueOf(o));
            }
        }
        return parts.isEmpty() ? String.valueOf(errors) : String.join(parts, '; ');
    }
}
