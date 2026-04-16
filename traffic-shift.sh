#!/bin/bash
# Script to shift traffic from Blue to Green target group
# Usage: ./traffic-shift.sh <blue_percentage> <green_percentage>
# Example: ./traffic-shift.sh 90 10 (shifts 90% to blue, 10% to green)

BLUE_TG_ARN="<your-blue-target-group-arn>"
GREEN_TG_ARN="<your-green-target-group-arn>"
LISTENER_ARN="<your-listener-arn>"
ALB_ARN="<your-alb-arn>"

BLUE_WEIGHT=${1:-100}
GREEN_WEIGHT=${2:-0}

if [ $# -ne 2 ]; then
    echo "Usage: $0 <blue_weight> <green_weight>"
    echo "Example: $0 90 10 (90% to blue, 10% to green)"
    exit 1
fi

echo "Shifting traffic: Blue=$BLUE_WEIGHT% -> Green=$GREEN_WEIGHT%"

# Create new listener rules with weighted routing
aws elbv2 create-rule \
    --listener-arn "$LISTENER_ARN" \
    --conditions Field=path-pattern,Values='/api/*' \
    --priority $((100 + RANDOM % 9000)) \
    --actions "type=forward,targetGroupArn=$BLUE_TG_ARN,weight=$BLUE_WEIGHT" "type=forward,targetGroupArn=$GREEN_TG_ARN,weight=$GREEN_WEIGHT"

echo "Traffic shift complete!"
