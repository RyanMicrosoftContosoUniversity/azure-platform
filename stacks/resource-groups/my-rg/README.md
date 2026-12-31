# Provisional private endpoint recovery

4 private endpoints are provisionally allocated here. The inert
`..\recovery-templates\private-endpoints.tf.txt` template and private inputs require
ownership, subnet, target service, connection approval and shared DNS review. Deleting an
endpoint can affect shared DNS records; recreation may assign different private addresses.
