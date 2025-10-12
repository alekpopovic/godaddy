## GoDaddy Domains API Client

This Ruby client provides a comprehensive interface to the GoDaddy Domains API with the following features:

### Key Features

- **Environment Support**: Works with both production and OTE (test) environments
- **Authentication**: Uses SSO-key based authentication (API key + secret)
- **Error Handling**: Custom `APIError` exception with response details
- **JSON Support**: Automatic JSON serialization/deserialization

### Usage Example

```ruby
# Initialize the client
client = GoDaddy::Domains::Client.new(
  api_key: 'your_api_key',
  api_secret: 'your_api_secret',
  environment: :production  # or :ote for testing
)

# List domains
domains = client.list_domains(limit: 10)

# Check domain availability
availability = client.check_availability('example.com')

# Get domain details
domain = client.get_domain('example.com')

# Update DNS records
client.replace_dns_records('example.com', [
  { type: 'A', name: '@', data: '192.168.1.1', ttl: 3600 }
])

# Get DNS records
records = client.get_dns_records('example.com')

# Purchase privacy
client.purchase_privacy('example.com', { agreed: true, agreedAt: Time.now.utc.iso8601 })
```

### API Coverage

The client implements all major endpoints from the GoDaddy Domains API:

- **Domain Management**: List, get, purchase, update, cancel, renew, transfer
- **DNS Records**: Get, add, replace, delete (with type and name filtering)
- **Contacts**: Get and update domain contacts
- **Privacy**: Purchase and manage privacy protection
- **Forwarding**: Configure domain forwarding
- **Nameservers**: Get and update nameservers
- **Verification**: Verify registrant email

### Authentication

Get your API credentials from the [GoDaddy Developer Portal](https://developer.godaddy.com/keys)

### Error Handling

```ruby
begin
  client.get_domain('nonexistent.com')
rescue GoDaddy::Domains::APIError => e
  puts "Error #{e.code}: #{e.message}"
  puts e.response.body if e.response
end
```
