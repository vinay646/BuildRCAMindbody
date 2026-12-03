@IsTest
private class MB_FX_PriceConverterTest {
    @IsTest static void convertsFromUsdSource() {
        List<CurrencyType> others = [SELECT IsoCode, ConversionRate, DecimalPlaces FROM CurrencyType WHERE IsActive = true AND IsoCode != 'USD' LIMIT 1];
        if (others.isEmpty()) return; // single-currency org
        String cur = others[0].IsoCode;
        Product2 p = new Product2(Name = 'FX test', ProductCode = 'FX-TEST', IsActive = true);
        insert p;
        Id std = Test.getStandardPricebookId();
        Pricebook2 usdBook = new Pricebook2(Name = 'FX USD', IsActive = true);
        insert usdBook;
        Pricebook2 localBook = new Pricebook2(Name = 'FX local', IsActive = true, MB_FX_Source_Pricebook__c = usdBook.Id);
        insert localBook;
        List<PricebookEntry> entries = new List<PricebookEntry>{
            new PricebookEntry(Pricebook2Id = std, Product2Id = p.Id, CurrencyIsoCode = 'USD', UnitPrice = 100, IsActive = true),
            new PricebookEntry(Pricebook2Id = std, Product2Id = p.Id, CurrencyIsoCode = cur, UnitPrice = 1, IsActive = true)
        };
        insert entries;
        PricebookEntry usdEntry = new PricebookEntry(Pricebook2Id = usdBook.Id, Product2Id = p.Id, CurrencyIsoCode = 'USD', UnitPrice = 200, IsActive = true);
        PricebookEntry local = new PricebookEntry(Pricebook2Id = localBook.Id, Product2Id = p.Id, CurrencyIsoCode = cur, UnitPrice = 1, IsActive = true);
        PricebookEntry manual = new PricebookEntry(Pricebook2Id = usdBook.Id, Product2Id = p.Id, CurrencyIsoCode = cur, UnitPrice = 7, IsActive = true, MB_FX_Manual_Price__c = true);
        insert new List<PricebookEntry>{ usdEntry, local, manual };

        Test.startTest();
        MB_FX_PriceConverter.Request r = new MB_FX_PriceConverter.Request();
        r.productId = p.Id;
        MB_FX_PriceConverter.Result res = MB_FX_PriceConverter.convert(new List<MB_FX_PriceConverter.Request>{ r })[0];
        MB_FX_PriceConverter.convert(new List<MB_FX_PriceConverter.Request>{ new MB_FX_PriceConverter.Request() });
        Test.stopTest();

        PricebookEntry s = [SELECT UnitPrice, MB_FX_Rate__c FROM PricebookEntry WHERE Pricebook2Id = :std AND CurrencyIsoCode = :cur];
        PricebookEntry l = [SELECT UnitPrice, MB_FX_Source_USD_Price__c FROM PricebookEntry WHERE Id = :local.Id];
        System.assert(res.updated >= 2, res.errors);
        System.assertEquals((100 * s.MB_FX_Rate__c).setScale(others[0].DecimalPlaces, System.RoundingMode.HALF_UP), s.UnitPrice, 'standard book converts from its own USD entry');
        System.assertEquals(200, l.MB_FX_Source_USD_Price__c, 'local book converts from its FX source book');
        System.assertEquals(7, [SELECT UnitPrice FROM PricebookEntry WHERE Id = :manual.Id].UnitPrice, 'manual price kept');
    }
}
