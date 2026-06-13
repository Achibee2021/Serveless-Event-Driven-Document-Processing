import json
import boto3
import urllib.parse
import uuid
from datetime import datetime

print("worker-Lambda wurde initialisiert")
s3_client = boto3.client('s3')
dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table('uploaded_documents-metadata-tf')

def lambda_handler(event, context):
    
    try:
        bucket = event['Records'][0]['s3']['bucket']['name']
        key = urllib.parse.unquote_plus(event['Records'][0]['s3']['object']['key'], encoding='utf-8')
        file_size = event['Records'][0]['s3']['object'].get('size', 0)

        print(f"LOG: Verarbeite Datei '{key}' aus Bucket '{bucket}'")

        extracted_text = "Kein lesbarer Text gefunden oder Format nicht unterstüzt."

        if key.endswith('.txt'):
            s3_response = s3_client.get_object(Bucket=bucket, Key=key)

            file_content = s3_response['Body'].read().decode('utf-8')

            extracted_text = file_content[:500]
            print(f"LOG: Text erfolgreich extrahiert! Vorschau: {extracted_text[:500]}...")

        elif key.endswith('.docx') or key.endswith('.pdf'):
            extracted_text = f"[Vorschau blockiert]: Binäre Datei ({key.split('.')[-1]}). Benötigt Extractor-Bibliothek."
            print(f"LOG: Binäre Datei erkannt. Text-Extraction übersprungen.")

        document_id = str(uuid.uuid4())
        timestamp = datetime.utcnow().isoformat()

        metadata_item = {
            'document_id': document_id,
            'file_name': key,
            'bucket_name': bucket,
            'file_size_bytes': file_size,
            'upload_at': timestamp,
            'extracted_text': extracted_text,
            'status': 'processed'

        }

        table.put_item(Item=metadata_item)
        print(f"LOG: Metadaten für Datei '{key}' in DynamoDB unter ID {document_id} gespeichert")


        return {
            'statusCode': 200,
            'body': json.dumps(f"Datei {key} erfolgreich vom Worker registriert")
        }

    except Exception as e:
        print(f"fehler im worker : {str(e)}")
        raise e

