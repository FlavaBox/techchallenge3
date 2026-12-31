output "instance_id" {
  description = "ID of the web server."
  value       = aws_instance.web.id
}

output "web_url" {
  description = "Address of the web page."
  value       = "http://${aws_instance.web.public_ip}"
}

output "ansible_bucket_name" {
  description = "Bucket Ansible uses to pass files to the server."
  value       = aws_s3_bucket.ansible.id
}
