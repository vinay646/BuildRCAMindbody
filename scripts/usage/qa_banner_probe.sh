#!/usr/bin/env bash
# Read-only: product Ids and quote field types for the recommendation banner; current QA quote record page (base64)
echo "PRODUCTS $(sf data query --query "SELECT Id, ProductCode FROM Product2 WHERE ProductCode IN ('MB-TAM','MB-DCV','MB-STR','MB-ACC','MB-ULT')" --target-org target --json | jq -c '[.result.records[] | [.ProductCode, .Id]]')"
echo "FIELDS $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name|test("^(Location_count__c|Prior_system__c)$")) | [.name, .type, ([.picklistValues[]?.value]|join("|"))]]')"
mkdir -p fp; sf project retrieve start --metadata "FlexiPage:RLM_Quote_Record_Page" --target-org target --target-metadata-dir fp --unzip --wait 10 --json > /dev/null 2>&1
echo "BEGIN_FP"; tar czf - -C fp . | base64 -w 0; echo; echo "END_FP"
