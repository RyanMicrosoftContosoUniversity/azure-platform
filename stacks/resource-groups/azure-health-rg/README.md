# Provisional private endpoint recovery

1 private endpoint is provisionally allocated here. The inert
`..\recovery-templates\private-endpoints.tf.txt` template and private inputs require
ownership, subnet, target service, connection approval and shared DNS review. Deleting an
endpoint can affect shared DNS records; recreation may assign different private addresses.
