@IsTest
private class MbAddLocationPlansTest {
    @IsTest
    static void handlesEmptyAndBadInput() {
        MbAddLocationPlans.Request r = new MbAddLocationPlans.Request();
        r.quoteId = '0Q0000000000000AAA';
        r.locationPlans = new List<String>{ '', 'nocolon', '001000000000000AAA:MB-XXX' };
        List<MbAddLocationPlans.Result> out = MbAddLocationPlans.addPlans(new List<MbAddLocationPlans.Request>{ r });
        System.assertEquals(true, out[0].success);
        System.assertEquals(0, out[0].addedCount);

        r.locationPlans = new List<String>{ '001000000000000AAA:MB-STR' };
        out = MbAddLocationPlans.addPlans(new List<MbAddLocationPlans.Request>{ r });
        System.assertEquals(false, out[0].success, 'missing quote is reported, not thrown');
        System.assertEquals('Monthly', MbAddLocationPlans.quoteBillingFrequency('0Q0000000000000AAA'));
        System.assertEquals(Date.today(), MbAddLocationPlans.quoteStartDate('0Q0000000000000AAA'));
    }
}
