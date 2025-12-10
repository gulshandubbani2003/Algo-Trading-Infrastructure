import json
import boto3
import logging

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

def handler(event, context):
    """
    Lambda function to start/stop EC2 instances based on EventBridge Scheduler input
    """
    try:
        # Parse the event
        action = event.get('action')
        instances = event.get('instances', [])
        
        if not action or not instances:
            logger.error("Missing required parameters: action and instances")
            return {
                'statusCode': 400,
                'body': json.dumps('Missing required parameters: action and instances')
            }
        #test
        # Initialize EC2 client
        ec2_client = boto3.client('ec2')
        
        # Describe instances to filter out tusta-backend-node-client and check state
        describe_response = ec2_client.describe_instances(InstanceIds=instances)
        
        # Filter out tusta-backend-node-client and instances in wrong state
        filtered_instances = []
        for reservation in describe_response['Reservations']:
            for instance in reservation['Instances']:
                instance_id = instance['InstanceId']
                state = instance['State']['Name']
                
                # Skip backend node
                tags = {tag['Key']: tag['Value'] for tag in instance.get('Tags', [])}
                if tags.get('Name') == 'tusta-backend-node-client' and tags.get('Service') == 'backend':
                    logger.info(f"Excluding instance {instance_id} (tusta-backend-node-client)")
                    continue
                
                # Skip instances in wrong state
                if action == 'start' and state not in ['stopped']:
                    logger.info(f"Skipping instance {instance_id} - already {state}")
                    continue
                elif action == 'stop' and state not in ['running']:
                    logger.info(f"Skipping instance {instance_id} - already {state}")
                    continue
                
                filtered_instances.append(instance_id)
        
        if not filtered_instances:
            logger.info("No instances to process")
            return {
                'statusCode': 200,
                'body': json.dumps('No instances to process')
            }
        
        if action == 'start':
            logger.info(f"Starting instances: {filtered_instances}")
            response = ec2_client.start_instances(InstanceIds=filtered_instances)
            logger.info(f"Start response: {response}")
            
        elif action == 'stop':
            logger.info(f"Stopping instances: {filtered_instances}")
            response = ec2_client.stop_instances(InstanceIds=filtered_instances)
            logger.info(f"Stop response: {response}")
            
        else:
            logger.error(f"Invalid action: {action}")
            return {
                'statusCode': 400,
                'body': json.dumps(f'Invalid action: {action}')
            }
        
        return {
            'statusCode': 200,
            'body': json.dumps(f'Successfully {action}ed instances: {filtered_instances}')
        }
        
    except Exception as e:
        logger.error(f"Error processing request: {str(e)}")
        return {
            'statusCode': 500,
            'body': json.dumps(f'Error: {str(e)}')
        }