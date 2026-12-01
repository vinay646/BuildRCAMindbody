#!/usr/bin/env bash
# Read-only: tokens of the active account statement template
sf data query --query "SELECT Name, IsActive, ExtractOmniDataTransformName, MapperOmniDataTransformName, TokenList FROM DocumentTemplate WHERE Name LIKE 'DefaultAccStmtTemplate%'" --target-org target --json 2>&1 | jq -c '.result.records[]? | {Name, IsActive, ExtractOmniDataTransformName, MapperOmniDataTransformName, tokens: ((.TokenList // "") | .[0:2500])}'
