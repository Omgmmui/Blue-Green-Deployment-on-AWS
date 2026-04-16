const AWS = require('aws-sdk');

const elbv2 = new AWS.ELBv2();
const sns = new AWS.SNS();

const BLUE_TG_NAME = process.env.BLUE_TG_NAME;
const GREEN_TG_NAME = process.env.GREEN_TG_NAME;
const ALB_NAME = process.env.ALB_NAME;
const SNS_TOPIC_ARN = process.env.SNS_TOPIC_ARN;

exports.handler = async (event) => {
    console.log('Received event:', JSON.stringify(event, null, 2));

    const alarmName = event.detail.alarmName;
    const newState = event.detail.state.value;
    const oldState = event.detail.state.previousState.value;

    console.log(`Alarm: ${alarmName}, Old State: ${oldState}, New State: ${newState}`);

    if (newState !== 'ALARM') {
        console.log('Alarm returned to OK state. No action needed.');
        return { statusCode: 200, body: 'No action needed' };
    }

    const isGreenAlarm = alarmName.includes('green') || alarmName.includes('Green');
    const isErrorAlarm = alarmName.includes('error') || alarmName.includes('Error') || alarmName.includes('5XX');
    const isLatencyAlarm = alarmName.includes('latency') || alarmName.includes('Latency');

    if (!isGreenAlarm || (!isErrorAlarm && !isLatencyAlarm)) {
        console.log('Not a green environment error/latency alarm. No auto-rollback.');
        return { statusCode: 200, body: 'Not a rollback-triggering alarm' };
    }

    console.log('CRITICAL: Auto-rollback triggered!');

    try {
        const listeners = await elbv2.describeListeners({ LoadBalancerArn: await getAlbArn() }).promise();
        const listener = listeners.Listeners.find(l => l.Port === 80 && l.Protocol === 'HTTP');

        if (!listener) {
            throw new Error('HTTP listener not found');
        }

        const targetGroups = await elbv2.describeTargetGroups({ Names: [BLUE_TG_NAME] }).promise();
        const blueTg = targetGroups.TargetGroups[0];

        await elbv2.modifyListener({
            ListenerArn: listener.ListenerArn,
            DefaultActions: [{
                Type: 'forward',
                TargetGroupArn: blueTg.TargetGroupArn
            }]
        }).promise();

        console.log('Traffic successfully routed to Blue target group');

        await sns.publish({
            Subject: `[ALERT] Auto-Rollback Executed - ${process.env.AWS_REGION}`,
            Message: `
Blue/Green Deployment Auto-Rollback Executed!

Alarm: ${alarmName}
Region: ${process.env.AWS_REGION}
Environment: ${process.env.AWS_LAMBDA_FUNCTION_NAME}

Traffic has been automatically routed back to the Blue environment due to:
- High error rate detected on Green OR
- High latency detected on Green

Action: Manual review required before next deployment.

Time: ${new Date().toISOString()}
            `,
            TopicArn: SNS_TOPIC_ARN
        }).promise();

        console.log('Notification sent');

        return {
            statusCode: 200,
            body: JSON.stringify({
                message: 'Auto-rollback executed successfully',
                rolledBackTo: BLUE_TG_NAME
            })
        };

    } catch (error) {
        console.error('Error during rollback:', error);

        await sns.publish({
            Subject: `[CRITICAL] Auto-Rollback FAILED - ${process.env.AWS_REGION}`,
            Message: `
ALERT: Auto-rollback FAILED!

Alarm: ${alarmName}
Region: ${process.env.AWS_REGION}
Error: ${error.message}

MANUAL INTERVENTION REQUIRED IMMEDIATELY!
            `,
            TopicArn: SNS_TOPIC_ARN
        }).promise();

        throw error;
    }
};

async function getAlbArn() {
    const lbs = await elbv2.describeLoadBalancers({ Names: [ALB_NAME] }).promise();
    return lbs.LoadBalancers[0].LoadBalancerArn;
}
