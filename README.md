# 🚀 Serverless Event-Driven Document Processing Pipeline

Eine vollständig automatisierte, serverlose Cloud-Infrastruktur zur automatischen Text-Extraktion und Metadaten-Speicherung von hochgeladenen Dokumenten. Aufgebaut nach dem **Infrastructure-as-Code (IaC)** Prinzip mittels **Terraform** auf **AWS**.

## 📐 Architektur-Übersicht

Die Pipeline ist komplett ereignisgesteuert (Event-Driven) und hochgradig skalierbar:

1. **REST-API Endpunkt:** Ein AWS API Gateway (v2 HTTP API) leitet alle Anfragen via `$default`-Route an die API-Lambda weiter.
2. **Dateiupload:** Eine in Python geschriebene **FastAPI** (ausgeführt über Mangum) nimmt Dokumente via `POST /upload` entgegen und speichert sie direkt im **AWS S3 Bucket**.
3. **Event-Trigger:** S3 löst bei jedem erfolgreichen Upload (`ObjectCreated`) ein Event aus und stößt die Worker-Lambda an.
4. **Asynchrone Verarbeitung:** Die Worker-Lambda streamt die Datei aus S3, extrahiert den Textinhalt (z. B. aus `.txt`) und speichert die extrahierten Daten sowie technische Metadaten in einer **Amazon DynamoDB (NoSQL)**.

---

## 🛠️ Verwendete Technologien & Konzepte

- **Infrastruktur:** Terraform (IaC)
- **Backend:** Python 3.11, FastAPI, Mangum, Boto3 (AWS SDK)
- **Compute:** AWS Lambda (Serverless)
- **Storage:** AWS S3 (Simple Storage Service)
- **Datenbank:** Amazon DynamoDB (NoSQL)
- **Sicherheit:** AWS IAM (Least Privilege Principle via dedizierte Rollen)
- **Monitoring:** AWS CloudWatch Logs

---

## 📂 Projektstruktur

```text
├── main.tf                 # Kompletter Terraform-Infrastruktur-Bauplan
├── api.zip                 # Deployment-Paket für FastAPI (inkl. Dependencies)
└── worker.zip              # Deployment-Paket für die Worker-Lambda

```

---

## Projekt Starten

1. Voraussetzungen

AWS CLI installiert & Konfiguriert (aws configure)
Terraform installiert

2. Deployement

cd terraform-document-pipeline(directory wo unsere terraform datei sich befindet)

terraform init

terraform plan

terraform apply

3. Pipeline testen

curl.exe -X POST -F "file=@deine_path_datei.txt" deine_api_gateway_provide_by_aws/upload

4. Ressources zerstören (Kostenkontrolle)

terraform destroy (sicherstellen, dass resource S3 im Bucket leer ist sonst kriest du an error.) Um es auch automatisch zu erledigen im code einfach (wo man die resource "aws_s3_bucket" anbaut) ganz unten den force_destroy = true hinfügen. Dies löscht zuert die Dateinund dann den Bucket.
