// READ ONLY: show the shape of RevSalesTrxn request classes (no PST call)
RevSalesTrxn.ConfigurationOptionsInput c = new RevSalesTrxn.ConfigurationOptionsInput();
System.debug(LoggingLevel.ERROR, 'CONFIG ' + JSON.serialize(c));
RevSalesTrxn.RecordResource r = new RevSalesTrxn.RecordResource(QuoteLineItem.getSObjectType(), 'POST');
System.debug(LoggingLevel.ERROR, 'REC ' + JSON.serialize(r));
RevSalesTrxn.RecordResource p = new RevSalesTrxn.RecordResource(Quote.getSObjectType(), 'PATCH', '0Q0i8000000BczdCAC');
System.debug(LoggingLevel.ERROR, 'RECP ' + JSON.serialize(p));
