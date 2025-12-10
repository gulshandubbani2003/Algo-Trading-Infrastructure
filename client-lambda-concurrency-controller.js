import { LambdaClient, PutProvisionedConcurrencyConfigCommand, DeleteProvisionedConcurrencyConfigCommand, ListVersionsByFunctionCommand } from '@aws-sdk/client-lambda';

const lambdaClient = new LambdaClient();

export const handler = async (event) => {
    try {
        // Your Lambda functions configuration
        const lambdaFunctions = [
            {
                name: 'client-order-execution'
            }
        ];

        // Get current time in IST
        const currentTime = new Date().toLocaleTimeString('en-US', { 
            timeZone: 'Asia/Calcutta',
            hour12: false 
        });
        
        console.log(`Current time (IST): ${currentTime}`);

        // Determine action based on time
        let action;
        if (currentTime >= "09:15" && currentTime <= "15:30") {
            action = 'enable';
            console.log('🟢 Business hours detected - Enabling provisioned concurrency...');
        } else {
            action = 'disable';
            console.log('🔴 Outside business hours - Disabling provisioned concurrency...');
        }

        if (action === 'enable') {
            console.log('Enabling provisioned concurrency for Lambda functions...');
            
            for (const lambdaFunc of lambdaFunctions) {
                try {
                    console.log(`Processing ${lambdaFunc.name}...`);
                    
                    // Get the latest version dynamically
                    const versionsCommand = new ListVersionsByFunctionCommand({
                        FunctionName: lambdaFunc.name
                    });
                    console.log(`Getting versions for ${lambdaFunc.name}...`);
                    const versions = await lambdaClient.send(versionsCommand);
                    console.log(`Found ${versions.Versions.length} versions for ${lambdaFunc.name}`);
                    
                    const latestVersion = versions.Versions
                        .filter(v => v.Version !== '$LATEST')
                        .sort((a, b) => parseInt(b.Version) - parseInt(a.Version))[0];
                    
                    if (latestVersion) {
                        console.log(`Setting concurrency for ${lambdaFunc.name} version ${latestVersion.Version}...`);
                        
                        // Set provisioned concurrency = 1 on latest version
                        const putCommand = new PutProvisionedConcurrencyConfigCommand({
                            FunctionName: lambdaFunc.name,
                            Qualifier: latestVersion.Version,
                            ProvisionedConcurrentExecutions: 1
                        });
                        await lambdaClient.send(putCommand);
                        
                        console.log(`✅ Enabled provisioned concurrency for ${lambdaFunc.name} (Version: ${latestVersion.Version})`);
                    } else {
                        console.log(`⚠️ No published version found for ${lambdaFunc.name}`);
                    }
                    
                } catch (error) {
                    console.error(`❌ Error enabling concurrency for ${lambdaFunc.name}:`, error.message);
                    console.error(`Full error:`, error);
                }
            }
            
            return {
                statusCode: 200,
                body: JSON.stringify({
                    message: 'Provisioned concurrency enabled for Lambda functions',
                    currentTime: currentTime,
                    action: action,
                    functions: lambdaFunctions.map(f => f.name)
                })
            };
            
        } else if (action === 'disable') {
            console.log('Disabling provisioned concurrency for Lambda functions...');
            
            for (const lambdaFunc of lambdaFunctions) {
                try {
                    console.log(`Processing ${lambdaFunc.name}...`);
                    
                    // Get the latest version dynamically
                    const versionsCommand = new ListVersionsByFunctionCommand({
                        FunctionName: lambdaFunc.name
                    });
                    console.log(`Getting versions for ${lambdaFunc.name}...`);
                    const versions = await lambdaClient.send(versionsCommand);
                    console.log(`Found ${versions.Versions.length} versions for ${lambdaFunc.name}`);
                    
                    const latestVersion = versions.Versions
                        .filter(v => v.Version !== '$LATEST')
                        .sort((a, b) => parseInt(b.Version) - parseInt(a.Version))[0];
                    
                    if (latestVersion) {
                        console.log(`Removing concurrency for ${lambdaFunc.name} version ${latestVersion.Version}...`);
                        
                        // Delete provisioned concurrency from latest version
                        const deleteCommand = new DeleteProvisionedConcurrencyConfigCommand({
                            FunctionName: lambdaFunc.name,
                            Qualifier: latestVersion.Version
                        });
                        await lambdaClient.send(deleteCommand);
                        
                        console.log(`✅ Disabled provisioned concurrency for ${lambdaFunc.name} (Version: ${latestVersion.Version})`);
                    } else {
                        console.log(`⚠️ No published version found for ${lambdaFunc.name}`);
                    }
                    
                } catch (error) {
                    if (error.name === 'ResourceNotFoundException') {
                        console.log(`ℹ️ No provisioned concurrency config found for ${lambdaFunc.name} (already disabled)`);
                    } else {
                        console.error(`❌ Error disabling concurrency for ${lambdaFunc.name}:`, error.message);
                        console.error(`Full error:`, error);
                    }
                }
            }
            
            return {
                statusCode: 200,
                body: JSON.stringify({
                    message: 'Provisioned concurrency disabled for Lambda functions',
                    currentTime: currentTime,
                    action: action,
                    functions: lambdaFunctions.map(f => f.name)
                })
            };
        }
        
    } catch (error) {
        console.error('Error:', error);
        return {
            statusCode: 500,
            body: JSON.stringify({
                error: error.message,
                message: 'Failed to manage Lambda provisioned concurrency'
            })
        };
    }
};
