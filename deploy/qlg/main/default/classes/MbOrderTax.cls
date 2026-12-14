/**
 * Location orders: recalculates an order's tax from the order's own shipping address (the location's Ship-To, set by
 * MB Order Location Payer) through Place Sales Transaction with pricing and configuration skipped, so prices stay as
 * quoted and only the tax is recalculated. Called by MB Location Order Activate Run before the order is activated.
 * Throws when Place Sales Transaction reports an error, so the flow can create a task for the rep.
 */
public with sharing class MbOrderTax {
    public class TaxException extends Exception {}

    @InvocableMethod(label='Recalculate order tax from its shipping address' category='Order'
        description='Recalculates tax only (pricing skipped) on each order through Place Sales Transaction.')
    public static void recalculate(List<String> orderIds) {
        for (String id : orderIds) {
            if (String.isBlank(id)) continue;
            RevSalesTrxn.RecordResource rec = new RevSalesTrxn.RecordResource(Order.getSObjectType(), 'PATCH', id);
            RevSalesTrxn.GraphRequest graph = new RevSalesTrxn.GraphRequest('mbOrderTax',
                new List<RevSalesTrxn.RecordWithReferenceRequest>{ new RevSalesTrxn.RecordWithReferenceRequest('refOrder', rec) });
            Object response = RevSalesTrxn.PlaceSalesTransactionExecutor.execute(graph,
                RevSalesTrxn.PricingPreferenceEnum.SKIP, RevSalesTrxn.ConfigurationExecutionEnum.SKIP,
                new RevSalesTrxn.ConfigurationOptionsInput(), null);
            Map<String, Object> r = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(response));
            if (r != null && r.get('isSuccess') == false) {
                throw new TaxException('Tax was not recalculated: ' + JSON.serialize(r.get('errorResponse')));
            }
        }
    }
}
