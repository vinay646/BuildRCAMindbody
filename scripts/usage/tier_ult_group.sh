#!/usr/bin/env bash
# Read-only: Ultimate group block of the Mindbody_Tier_Selection_Model rules
API="/services/data/v$ORG_API"
sf api request rest "$API/tooling/sobjects/ExpressionSetDefinitionVersion/9QBi800000016plGAA/ConstraintModel" --target-org target 2>&1 | sed -n '240,300p' | grep -v "^\s*$" | sed 's/^/T /'
