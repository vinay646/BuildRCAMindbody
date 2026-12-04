#!/usr/bin/env bash
# Read-only: which pricing procedure quotes use (revenue settings, procedure plans), and the pricing procedure list
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "RevenueManagementSettings" "IndustriesPricingSettings" "ProcedurePlanDefinition" --target-org target --json >/dev/null 2>&1
for f in $(find . -name "*.settings-meta.xml" -o -name "*.procedurePlanDefinition-meta.xml"); do echo "FILE $f"; grep -i -E "procedure|pricing|expressionset|plan" "$f" | sed 's/^\s*//' | head -40; done
echo "PPD $(q "SELECT Id, DeveloperName, PrimaryObject, ProcessType FROM ProcedurePlanDefinition")"
echo "PPDV $(q "SELECT Id, ProcedurePlanDefinition.DeveloperName, IsActive, EffectiveFrom FROM ProcedurePlanDefinitionVersion")"
echo "PPS $(q "SELECT ProcedurePlanVersion.ProcedurePlanDefinition.DeveloperName, SectionType, SubSectionType, Sequence FROM ProcedurePlanSection")"
echo "PPO $(q "SELECT ProcedurePlanSection.SectionType, ExpressionSetDefinition.DeveloperName, ExpressionSetApiName, Priority, ResolutionType FROM ProcedurePlanOption")"
echo "ES $(q "SELECT ApiName, UsageType FROM ExpressionSet WHERE UsageType LIKE '%Pricing%'")"
