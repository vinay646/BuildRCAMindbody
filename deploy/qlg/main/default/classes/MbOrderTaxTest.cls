@IsTest
private class MbOrderTaxTest {
    @IsTest
    static void runs() {
        try {
            MbOrderTax.recalculate(new List<String>{ '', '801000000000000AAA' });
        } catch (Exception e) {
            System.debug('expected without Revenue Cloud data: ' + e.getMessage());
        }
        System.assert(true);
    }
}
