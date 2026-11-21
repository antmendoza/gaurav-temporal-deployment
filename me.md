rm -rf ~/.aws/sso/cache ~/.aws/cli/cache 


&& aws configure sso --profile temporal-euw3


export AWS_PROFILE=temporal-euw3                                                                                
export AWS_REGION=eu-west-3                                                                                     
export TF_VAR_region=eu-west-3                                                                                  
export REGION=eu-west-3                                                                                         
export TF_STATE_BUCKET=temporal-dev-tfstate-238858505976-eu-west-3

cd ~/dev/temporal/temporal-server-play/gaurav-temporal-deployment/terraform/bootstrap                           
terraform workspace select eu-west-3                                                                            
terraform apply -var "bucket_name=$TF_STATE_BUCKET"




---

cd ../cluster                                                                                                   
terraform init -reconfigure \
-backend-config="bucket=$TF_STATE_BUCKET" \
-backend-config="region=eu-west-3"                                                                   
terraform apply




#### 

global-namespace/aws.sh deploy
yes
copy IP into [gcp-values.yaml](global-namespace/gcp-values.yaml)
global-namespace/aws.sh deploy
yes



global-namespace/gcp.sh deploy
yes
copy IP into [aws-values.yaml](global-namespace/aws-values.yaml)
global-namespace/gcp.sh deploy
yes



1. Run deploy on both sides. It creates the infrastructure and prints each side's NAT IP.
2. Put the new NAT IPs into the overlay files: the AWS IP goes in gcp-values.yaml, the GCP IP in     
   aws-values.yaml.
3. Run deploy on both sides again. Terraform has nothing to change this time, and Helm updates the   
   frontend allowlists with the new IPs.
4. Step 6: connect the clusters. This needs both allowlists correct, otherwise cluster upsert times  
   out.
5. Step 7: create the replicated namespace. It needs step 6 first, because the namespace lists both  
   clusters and each side has to know about the other.                                               



GCP
http://34.14.27.153:8080/namespaces/replicated/workflows

AWS
http://a7ff0ff2145a24a408b49d9aadab3c5e-089411612a4fd7ba.elb.eu-west-3.amazonaws.com/




kubectl -n temporal exec deploy/temporal-admintools -- temporal operator namespace describe --namespace replicated |  grep ReplicationConfig.ActiveClusterName





