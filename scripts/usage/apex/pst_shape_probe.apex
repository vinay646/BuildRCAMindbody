// READ ONLY: show the shape of RevSalesTrxn request classes (no PST call)
RevSalesTrxn.ConfigurationOptionsInput c = new RevSalesTrxn.ConfigurationOptionsInput();
System.debug(LoggingLevel.ERROR, 'CONFIG ' + JSON.serialize(c));
RevSalesTrxn.RecordResource r = new RevSalesTrxn.RecordResource(QuoteLineItem.getSObjectType(), 'POST');
System.debug(LoggingLevel.ERROR, 'REC ' + String.valueOf(r));
r.fieldValues = new Map<String, Object>{ 'Quantity' => 1 };
System.debug(LoggingLevel.ERROR, 'REC2 ' + String.valueOf(r));
