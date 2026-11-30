#!/usr/bin/env bash
# Read-only: all BillingAccount / BillingArrangementLine fields (incl. ones hidden by field security) and the running user's access
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)]'; }
for o in BillingAccount BillingArrangementLine; do
echo "$o $(q "SELECT QualifiedApiName, DataType FROM FieldDefinition WHERE EntityDefinition.QualifiedApiName = '$o'" | jq -c '[.[] | [.QualifiedApiName, .DataType]]')"
echo "$o FLS $(q "SELECT Field, PermissionsRead, PermissionsEdit, Parent.Name FROM FieldPermissions WHERE SobjectType = '$o'" | jq -c '[.[] | [.Field, .PermissionsEdit, .Parent.Name]]')"
done
