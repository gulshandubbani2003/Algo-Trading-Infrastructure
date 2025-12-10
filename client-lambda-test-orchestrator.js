import { LambdaClient, InvokeCommand } from '@aws-sdk/client-lambda';

const lambdaClient = new LambdaClient();

// Test payloads extracted from each lambda's test_lambda() function
const lambdaTestConfigs = [
    {
        name: 'client-prompt-lambda',
        payload: {
            Records: [
                {
                    messageId: 'test-message-1',
                    body: JSON.stringify({
                        userPrompt: 'Buy when current price is above EMA 200 and exit when price is below ems 200.',
                        isModification: false,
                        hashKey: 'dfc9d48a-e0c7-44be-9a65-53508c5a9bb1',
                        userId: '2JadAvsboBaLCh6wPbPYmjpsB4F2'
                    })
                }
            ]
        }
    },
    {
        name: 'client-condition-validator',
        payload: {
            Records: [
                {
                    body: JSON.stringify({
                        condition: {
                            operation: 'and',
                            conditions: [
                                {
                                    left: { indicator: 'sma', candleOffset: 0 },
                                    right: { indicator: 'sma', candleOffset: 1 },
                                    operation: 'equal'
                                }
                            ]
                        },
                        hashKey: '2e735776ccd1377954287bfd206cbbe7'
                    }),
                    messageId: '12345'
                }
            ]
        }
    },
    {
        name: 'client-logs-manager',
        payload: {
            Records: [
                {
                    messageId: 'test-message-0',
                    receiptHandle: 'test-receipt-handle',
                    body: JSON.stringify({
                        userId: 'nIWydhi5LsblN9cX8sVd2HN5q7p2',
                        sessionToken: '31b4656e-0ef0-4d28-b72d-7d3b514c6b11',
                        timestamp: '2025-08-26T16:54:16+05:30',
                        eventType: 'LOGIN',
                        eventName: 'POST /v2/users/login',
                        statusCode: 200,
                        message: 'Login successful',
                        device: {
                            os: 'Windows 11',
                            browser: 'Chrome 137.0',
                            isMobile: false,
                            screenResolution: '1920x1080',
                            ipAddress: '192.14.55.20'
                        }
                    }),
                    attributes: {
                        ApproximateReceiveCount: '1',
                        SentTimestamp: '1756212078035'
                    },
                    messageAttributes: {},
                    md5OfBody: 'test',
                    eventSource: 'aws:sqs',
                    eventSourceARN: 'arn:aws:sqs:ap-south-1:123456789012:tusta-logs-queue',
                    awsRegion: 'ap-south-1'
                },
                {
                    messageId: 'test-message-1',
                    receiptHandle: 'test-receipt-handle',
                    body: JSON.stringify({
                        userId: 'nIWydhi5LsblN9cX8sVd2HN5q7p2',
                        sessionToken: '31b4656e-0ef0-4d28-b72d-7d3b514c6b11',
                        timestamp: '2025-08-26T16:54:32+05:30',
                        eventType: 'API_CALL',
                        eventName: 'POST /v2/ai_prompt/validate_conditions',
                        statusCode: 200,
                        message: 'validateConditions',
                        device: {
                            os: 'Windows 11',
                            browser: 'Chrome 137.0',
                            isMobile: false,
                            screenResolution: '1920x1080',
                            ipAddress: '192.14.55.20'
                        }
                    }),
                    attributes: {
                        ApproximateReceiveCount: '1',
                        SentTimestamp: '1756212078035'
                    },
                    messageAttributes: {},
                    md5OfBody: 'test',
                    eventSource: 'aws:sqs',
                    eventSourceARN: 'arn:aws:sqs:ap-south-1:123456789012:tusta-logs-queue',
                    awsRegion: 'ap-south-1'
                }
            ]
        }
    },
    {
        name: 'client-backtesting-lambda',
        payload: {
            strategy: {
                strategy_name: 'Test Strategy',
                instrument: 'NIFTY',
                year: 2024,
                start_date: '2024-01-01',
                end_date: '2024-12-10',
                start_time: '2024-01-01T09:15:00+05:30',
                end_time: '2024-01-01T15:30:00+05:30',
                indicators: {
                    ema_20: {
                        type: 'ema',
                        params: {
                            length: 20
                        },
                        source: 'close',
                        timeframe: '1m'
                    }
                },
                entry_conditions: {
                    operation: 'and',
                    conditions: [
                        {
                            operation: 'above',
                            left: {
                                indicator: 'ema_20',
                                candle_offset: 0
                            },
                            right: {
                                constant: 100
                            }
                        }
                    ]
                },
                exit_conditions: {
                    operation: 'or',
                    conditions: [
                        {
                            operation: 'below',
                            left: {
                                indicator: 'ema_20',
                                candle_offset: 0
                            },
                            right: {
                                constant: 90
                            }
                        }
                    ]
                },
                entry_legs: [
                    {
                        expiry: 'W',
                        lots: 1,
                        moneyness: 0,
                        order_direction: 'BUY',
                        strike_direction: 'CALL'
                    }
                ],
                exit_legs: [
                    {
                        expiry: 'W',
                        lots: 1,
                        moneyness: 0,
                        order_direction: 'SELL',
                        strike_direction: 'CALL'
                    }
                ]
            }
        }
    },
    {
        name: 'client-trade-execution-lambda',
        payload: {}
    }
];

export const handler = async (event) => {
    console.log('🧪 Starting Lambda test orchestration at 10 AM IST...');
    
    const results = [];
    
    for (const config of lambdaTestConfigs) {
        try {
            console.log(`\n📋 Testing Lambda: ${config.name}`);
            console.log(`   Payload: ${JSON.stringify(config.payload).substring(0, 100)}...`);
            
            const invokeCommand = new InvokeCommand({
                FunctionName: config.name,
                Payload: JSON.stringify(config.payload),
                InvocationType: 'RequestResponse'
            });
            
            const response = await lambdaClient.send(invokeCommand);
            
            // Decode the response payload
            const responsePayload = JSON.parse(
                new TextDecoder().decode(response.Payload)
            );
            
            // Check for errors
            if (responsePayload.errorMessage) {
                console.error(`   ❌ ${config.name} failed: ${responsePayload.errorMessage}`);
                results.push({
                    functionName: config.name,
                    status: 'failed',
                    error: responsePayload.errorMessage
                });
            } else {
                console.log(`   ✅ ${config.name} succeeded`);
                results.push({
                    functionName: config.name,
                    status: 'success',
                    response: responsePayload
                });
            }
            
        } catch (error) {
            console.error(`   ❌ ${config.name} invocation error:`, error.message);
            results.push({
                functionName: config.name,
                status: 'error',
                error: error.message
            });
        }
    }
    
    const successCount = results.filter(r => r.status === 'success').length;
    const failCount = results.filter(r => r.status !== 'success').length;
    
    console.log(`\n📊 Test Summary: ${successCount} succeeded, ${failCount} failed`);
    
    return {
        statusCode: failCount === 0 ? 200 : 207, // 207 = Multi-Status
        body: JSON.stringify({
            message: 'Lambda test orchestration completed',
            summary: {
                total: results.length,
                succeeded: successCount,
                failed: failCount
            },
            results: results
        })
    };
};

