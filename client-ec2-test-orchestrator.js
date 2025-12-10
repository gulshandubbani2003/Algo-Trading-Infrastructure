import https from 'https';
import http from 'http';

// WebSocket support - requires ws package to be bundled
// For now, WebSocket tests are optional and will be skipped if ws is not available
let WebSocket = null;

// Lazy load WebSocket library
async function loadWebSocket() {
    if (WebSocket !== null) {
        return WebSocket;
    }
    try {
        const wsModule = await import('ws');
        WebSocket = wsModule.WebSocket;
        return WebSocket;
    } catch (error) {
        console.log('WebSocket library not available, WebSocket tests will be skipped');
        WebSocket = false; // Mark as unavailable
        return null;
    }
}

// Test configuration extracted from health_check_all.sh
const ec2TestConfigs = [
    {
        name: 'backend-domain',
        type: 'http',
        url: null, // Will be constructed from domain
        path: '/ping', // Default, can be overridden by HEALTH_CHECK_PATH env var
        method: 'GET'
    },
    {
        name: 'login',
        type: 'http',
        url: null, // Will be constructed from domain
        path: '/v2/users/login',
        method: 'POST',
        body: JSON.stringify({
            device: {
                os: 'Windows 11',
                browser: 'Chrome 137.0',
                screenResolution: '1920x1080',
                isMobile: false,
                ipAddress: '192.14.55.20'
            }
        }),
        headers: {
            'Content-Type': 'application/json'
        }
    },
    {
        name: 'websocket-domain',
        type: 'websocket',
        url: null, // Will be constructed from domain
        path: '/ws/'
    },
    {
        name: 'postgres-listener',
        type: 'websocket',
        url: null, // Will be constructed from domain
        path: '/postgres-listener',
        subscriptionPayload: JSON.stringify({
            user_id: 'Iq2lMl7igLaKP4nPYZEUtddW0cm2',
            channels: ['positions_stream']
        })
    }
];

// Helper function to make HTTP request
function makeHttpRequest(url, options = {}) {
    return new Promise((resolve, reject) => {
        const urlObj = new URL(url);
        const isHttps = urlObj.protocol === 'https:';
        const client = isHttps ? https : http;
        
        const requestOptions = {
            hostname: urlObj.hostname,
            port: urlObj.port || (isHttps ? 443 : 80),
            path: urlObj.pathname + urlObj.search,
            method: options.method || 'GET',
            headers: options.headers || {},
            timeout: 8000
        };

        const req = client.request(requestOptions, (res) => {
            let data = '';
            res.on('data', (chunk) => {
                data += chunk;
            });
            res.on('end', () => {
                if (res.statusCode >= 200 && res.statusCode < 400) {
                    resolve({ status: 'PASS', statusCode: res.statusCode });
                } else {
                    resolve({ status: 'FAIL', statusCode: res.statusCode, message: `HTTP ${res.statusCode}` });
                }
            });
        });

        req.on('error', (error) => {
            resolve({ status: 'FAIL', error: error.message });
        });

        req.on('timeout', () => {
            req.destroy();
            resolve({ status: 'FAIL', error: 'Request timeout' });
        });

        if (options.body) {
            req.write(options.body);
        }

        req.end();
    });
}

// Helper function to test WebSocket connection
async function testWebSocket(url, subscriptionPayload = null) {
    const WSLib = await loadWebSocket();
    if (!WSLib) {
        return { status: 'SKIP', message: 'WebSocket library not available' };
    }

    return new Promise((resolve) => {

        try {
            const ws = new WSLib(url, {
                handshakeTimeout: 5000
            });

            let resolved = false;

            const timeout = setTimeout(() => {
                if (!resolved) {
                    resolved = true;
                    ws.close();
                    resolve({ status: 'FAIL', error: 'WebSocket connection timeout' });
                }
            }, 10000);

            ws.on('open', () => {
                console.log(`WebSocket connected to ${url}`);
                if (subscriptionPayload) {
                    ws.send(subscriptionPayload);
                }
                // For simple connection test, we consider open as success
                if (!resolved) {
                    resolved = true;
                    clearTimeout(timeout);
                    ws.close();
                    resolve({ status: 'PASS', message: 'WebSocket connection successful' });
                }
            });

            ws.on('message', (data) => {
                const message = data.toString();
                // Check for expected patterns
                if (message.includes('"userId":"Iq2lMl7igLaKP4nPYZEUtddW0cm2"') || 
                    message.includes('payload')) {
                    if (!resolved) {
                        resolved = true;
                        clearTimeout(timeout);
                        ws.close();
                        resolve({ status: 'PASS', message: 'WebSocket message received' });
                    }
                }
            });

            ws.on('error', (error) => {
                if (!resolved) {
                    resolved = true;
                    clearTimeout(timeout);
                    resolve({ status: 'FAIL', error: error.message });
                }
            });

            ws.on('close', () => {
                if (!resolved) {
                    resolved = true;
                    clearTimeout(timeout);
                    // If we got here without error, connection was established
                    resolve({ status: 'PASS', message: 'WebSocket connection established' });
                }
            });
        } catch (error) {
            resolve({ status: 'FAIL', error: error.message });
        }
    });
}

// Test backend HTTP health check
async function testBackendDomain(domain, healthPath = '/ping') {
    // Try HTTPS first, then HTTP
    const httpsUrl = `https://${domain}${healthPath}`;
    const httpUrl = `http://${domain}${healthPath}`;

    console.log(`Testing backend domain: ${httpsUrl}`);
    const httpsResult = await makeHttpRequest(httpsUrl);
    
    if (httpsResult.status === 'PASS') {
        return { name: 'backend-domain', ...httpsResult };
    }

    console.log(`HTTPS failed, trying HTTP: ${httpUrl}`);
    const httpResult = await makeHttpRequest(httpUrl);
    return { name: 'backend-domain', ...httpResult };
}

// Test login functionality
async function testLogin(domain, authToken = 'rehan') {
    const loginUrl = `https://${domain}/v2/users/login`;
    const loginData = JSON.stringify({
        device: {
            os: 'Windows 11',
            browser: 'Chrome 137.0',
            screenResolution: '1920x1080',
            isMobile: false,
            ipAddress: '192.14.55.20'
        }
    });

    console.log(`Testing login: ${loginUrl}`);
    const result = await makeHttpRequest(loginUrl, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json',
            'Authorization': authToken
        },
        body: loginData
    });

    return { name: 'login', ...result };
}

// Test WebSocket connection
async function testWebSocketDomain(domain, backendHealthy = true) {
    if (!backendHealthy) {
        console.log('Backend is unhealthy, skipping WebSocket check');
        return { name: 'websocket-domain', status: 'FAIL', error: 'Backend unhealthy' };
    }

    const wsUrl = `wss://${domain}/ws/`;
    console.log(`Testing WebSocket: ${wsUrl}`);
    const result = await testWebSocket(wsUrl);
    return { name: 'websocket-domain', ...result };
}

// Test Postgres listener WebSocket
async function testPostgresListener(domain) {
    const wsUrl = `wss://${domain}/postgres-listener`;
    const subscriptionPayload = JSON.stringify({
        user_id: 'Iq2lMl7igLaKP4nPYZEUtddW0cm2',
        channels: ['positions_stream']
    });

    console.log(`Testing Postgres listener: ${wsUrl}`);
    const result = await testWebSocket(wsUrl, subscriptionPayload);
    return { name: 'postgres-listener', ...result };
}

export const handler = async (event) => {
    console.log('🔍 Starting EC2 service health check orchestration at 10 AM IST...');
    
    // Parse event input if it's a string (EventBridge passes JSON as string)
    let eventData = event;
    if (typeof event === 'string') {
        try {
            eventData = JSON.parse(event);
        } catch (e) {
            // If parsing fails, use original event
            eventData = event;
        }
    }
    
    // Get domain from event input or environment variable
    const domain = (eventData.domain && eventData.domain.trim() !== '') 
        ? eventData.domain 
        : (process.env.DOMAIN_NAME || process.env.Domain_Name || '');
    
    if (!domain) {
        return {
            statusCode: 400,
            body: JSON.stringify({
                error: 'Domain name not provided',
                message: 'Please provide domain name via event.domain or DOMAIN_NAME environment variable'
            })
        };
    }

    console.log(`Testing services for domain: ${domain}`);
    
    const results = [];
    
    // Test 1: Backend HTTP health check
    try {
        const healthPath = process.env.HEALTH_CHECK_PATH || '/ping';
        const backendResult = await testBackendDomain(domain, healthPath);
        results.push(backendResult);
        console.log(`✅ Backend domain: ${backendResult.status}`);
    } catch (error) {
        console.error(`❌ Backend domain test error:`, error.message);
        results.push({
            name: 'backend-domain',
            status: 'FAIL',
            error: error.message
        });
    }
    
    // Test 2: Login functionality
    try {
        const authToken = process.env.LOGIN_AUTH_TOKEN || 'rehan';
        const loginResult = await testLogin(domain, authToken);
        results.push(loginResult);
        console.log(`✅ Login: ${loginResult.status}`);
    } catch (error) {
        console.error(`❌ Login test error:`, error.message);
        results.push({
            name: 'login',
            status: 'FAIL',
            error: error.message
        });
    }
    
    // Test 3: WebSocket connection (only if backend is healthy)
    try {
        const backendHealthy = results.find(r => r.name === 'backend-domain')?.status === 'PASS';
        const wsResult = await testWebSocketDomain(domain, backendHealthy);
        results.push(wsResult);
        console.log(`✅ WebSocket: ${wsResult.status}`);
    } catch (error) {
        console.error(`❌ WebSocket test error:`, error.message);
        results.push({
            name: 'websocket-domain',
            status: 'FAIL',
            error: error.message
        });
    }
    
    // Test 4: Postgres listener WebSocket
    try {
        const pgResult = await testPostgresListener(domain);
        results.push(pgResult);
        console.log(`✅ Postgres listener: ${pgResult.status}`);
    } catch (error) {
        console.error(`❌ Postgres listener test error:`, error.message);
        results.push({
            name: 'postgres-listener',
            status: 'FAIL',
            error: error.message
        });
    }
    
    const successCount = results.filter(r => r.status === 'PASS').length;
    const failCount = results.filter(r => r.status === 'FAIL').length;
    
    console.log(`\n📊 Test Summary: ${successCount} succeeded, ${failCount} failed`);
    
    return {
        statusCode: failCount === 0 ? 200 : 207, // 207 = Multi-Status
        body: JSON.stringify({
            message: 'EC2 service health check orchestration completed',
            domain: domain,
            summary: {
                total: results.length,
                succeeded: successCount,
                failed: failCount
            },
            results: results
        })
    };
};

