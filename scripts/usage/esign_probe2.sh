#!/usr/bin/env bash
# Read-only: e-signature config objects and DocumentEnvelope status values
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
for o in DocumentEnvelope ESignatureConfig ESignatureEnvelopeConfig UserEsignVendorIdentifier DocumentGenerationSetting; do
 echo "DESC $o $(sf sobject describe --sobject $o --target-org target --json 2>/dev/null | jq -c '[.result.fields[] | select(.name|test("^(Id|OwnerId|IsDeleted|CreatedDate|CreatedById|LastModifiedDate|LastModifiedById|SystemModstamp|LastViewedDate|LastReferencedDate|CurrencyIsoCode)$")|not) | {n:.name, t:.type, p:([.picklistValues[]?.value]|join("|")), r:(if (.referenceTo|length)>4 then "many" else (.referenceTo|join(",")) end)}]')"
 echo "ROWS $o $(q "SELECT FIELDS(STANDARD) FROM $o LIMIT 5")"
done
