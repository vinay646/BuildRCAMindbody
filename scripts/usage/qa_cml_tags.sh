#!/usr/bin/env bash
# Read-only: constraint model links (tags) of Mindbody Plans
sf data query --query "SELECT ConstraintModelTag, ConstraintModelTagType FROM ExpressionSetConstraintObj WHERE ExpressionSetId = '9QLi800000078GzGAI' ORDER BY ConstraintModelTagType, ConstraintModelTag" --target-org target --json | jq -r '.result.records[] | "TAG \(.ConstraintModelTagType) \(.ConstraintModelTag)"'
