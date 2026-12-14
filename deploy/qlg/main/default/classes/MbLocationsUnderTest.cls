@IsTest
private class MbLocationsUnderTest {
    @IsTest
    static void emptyAndPath() {
        MbLocationsUnder.Request r = new MbLocationsUnder.Request();
        r.accountId = '001000000000000AAA';
        List<MbLocationsUnder.Result> out = MbLocationsUnder.find(new List<MbLocationsUnder.Request>{ r });
        System.assertEquals(0, out[0].locations.size());
        Account region = new Account(Name = 'Region');
        Account franchise = new Account(Name = 'Franchise');
        franchise.putSObject('Parent', region);
        Account loc = new Account(Name = 'Loc');
        loc.putSObject('Parent', franchise);
        loc.ParentId = '001000000000001AAA';
        franchise.ParentId = '001000000000002AAA';
        region.ParentId = '001000000000003AAA';
        System.assertEquals('Region > Franchise', MbLocationsUnder.path(loc, '001000000000003AAA'));
    }
}
