/**
 * Converts other-currency price book entries from their USD source entry:
 *   price = USD price x (rate of the entry's currency / rate of USD), rounded to the currency's decimals.
 * Source entry = same product + selling model, USD, in the price book's FX Source Price Book
 * (or the same price book when blank). Entries marked FX Manual Price are skipped.
 * Rates: today's dated rate when advanced currency management has one, else the currency's rate.
 * Called from the MB FX flows (USD price change, new currency entry, daily rate refresh).
 */
public without sharing class MB_FX_PriceConverter {
    public static final String SOURCE_CURRENCY = 'USD';

    public class Request {
        @InvocableVariable(label='Product Id (blank = all products)') public Id productId;
    }
    public class Result {
        @InvocableVariable(label='Entries updated') public Integer updated = 0;
        @InvocableVariable(label='Entries without a USD source') public Integer noSource = 0;
        @InvocableVariable(label='Errors') public String errors = '';
    }

    @InvocableMethod(label='MB Convert USD Prices to Other Currencies' description='Sets other-currency price book entry prices from their USD entry using the org conversion rates.' category='Pricing')
    public static List<Result> convert(List<Request> requests) {
        Set<Id> productIds = new Set<Id>();
        Boolean all = false;
        for (Request r : requests) { if (r == null || r.productId == null) all = true; else productIds.add(r.productId); }
        Result res = run(all ? null : productIds);
        List<Result> out = new List<Result>();
        for (Integer i = 0; i < requests.size(); i++) out.add(res);
        return out;
    }

    public static Result run(Set<Id> productIds) {
        String srcCur = SOURCE_CURRENCY;
        Result res = new Result();
        Map<String, Decimal> rates = new Map<String, Decimal>();
        Map<String, Integer> decimalsByCode = new Map<String, Integer>();
        for (CurrencyType c : [SELECT IsoCode, ConversionRate, DecimalPlaces FROM CurrencyType WHERE IsActive = true]) {
            rates.put(c.IsoCode, c.ConversionRate); decimalsByCode.put(c.IsoCode, c.DecimalPlaces);
        }
        try {
            for (SObject d : Database.query('SELECT IsoCode, ConversionRate FROM DatedConversionRate WHERE StartDate <= TODAY AND NextStartDate > TODAY')) {
                rates.put((String) d.get('IsoCode'), (Decimal) d.get('ConversionRate'));
            }
        } catch (Exception e) { /* advanced currency management off: use CurrencyType rates */ }
        if (!rates.containsKey(SOURCE_CURRENCY)) { res.errors = 'USD is not an active currency'; return res; }

        Map<Id, Id> sourceBook = new Map<Id, Id>();
        for (Pricebook2 pb : [SELECT Id, MB_FX_Source_Pricebook__c FROM Pricebook2]) {
            sourceBook.put(pb.Id, pb.MB_FX_Source_Pricebook__c != null ? pb.MB_FX_Source_Pricebook__c : pb.Id);
        }

        String scope = productIds == null ? '' : ' AND Product2Id IN :productIds';
        Map<String, PricebookEntry> usd = new Map<String, PricebookEntry>();
        for (PricebookEntry e : Database.query('SELECT Id, Pricebook2Id, Product2Id, ProductSellingModelId, UnitPrice FROM PricebookEntry WHERE IsActive = true AND CurrencyIsoCode = :srcCur' + scope)) {
            usd.put(key(e.Pricebook2Id, e.Product2Id, e.ProductSellingModelId), e);
        }

        List<PricebookEntry> changes = new List<PricebookEntry>();
        Datetime now = System.now();
        for (PricebookEntry e : Database.query('SELECT Id, Pricebook2Id, Product2Id, ProductSellingModelId, CurrencyIsoCode, UnitPrice, MB_FX_Rate__c, MB_FX_Source_USD_Price__c FROM PricebookEntry WHERE CurrencyIsoCode != :srcCur AND MB_FX_Manual_Price__c = false' + scope)) {
            PricebookEntry src = usd.get(key(sourceBook.get(e.Pricebook2Id), e.Product2Id, e.ProductSellingModelId));
            if (src == null || !rates.containsKey(e.CurrencyIsoCode)) { res.noSource++; continue; }
            Decimal rate = (rates.get(e.CurrencyIsoCode) / rates.get(SOURCE_CURRENCY)).setScale(6);
            Integer dp = decimalsByCode.containsKey(e.CurrencyIsoCode) ? decimalsByCode.get(e.CurrencyIsoCode) : 2;
            Decimal price = (src.UnitPrice * rate).setScale(dp, System.RoundingMode.HALF_UP);
            if (price != e.UnitPrice || rate != e.MB_FX_Rate__c || src.UnitPrice != e.MB_FX_Source_USD_Price__c) {
                changes.add(new PricebookEntry(Id = e.Id, UnitPrice = price, MB_FX_Rate__c = rate,
                    MB_FX_Source_USD_Price__c = src.UnitPrice, MB_FX_Converted_On__c = now));
            }
        }
        Integer i = 0;
        for (Database.SaveResult sr : Database.update(changes, false)) {
            if (sr.isSuccess()) res.updated++;
            else if (res.errors.length() < 900) res.errors += changes[i].Id + ': ' + sr.getErrors()[0].getMessage() + '; ';
            i++;
        }
        return res;
    }

    private static String key(Id book, Id product, Id model) { return book + '|' + product + '|' + model; }
}
