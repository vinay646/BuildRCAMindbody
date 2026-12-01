#!/usr/bin/env bash
# CHANGES QA: activates Data Mapper MBAccountStatement
echo "ACTIVATE $(sf data update record --sobject OmniDataTransform --record-id 0jIi80000001hPVEAY --values "IsActive=true" --target-org target --json 2>&1 | jq -c '{status, message}')"
echo "NOW $(sf data query --query "SELECT Name, IsActive FROM OmniDataTransform WHERE Id = '0jIi80000001hPVEAY'" --target-org target --json | jq -c '[.result.records[] | {Name, IsActive}]')"
