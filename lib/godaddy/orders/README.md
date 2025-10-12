# Initialize the client

```ruby
client = GoDaddy::Orders::Client.new(
  api_key: 'your_api_key',
  api_secret: 'your_api_secret',
  environment: :production # or :ote for test environment
)
```

# List all orders

```ruby
orders = client.list_orders
```

# List orders with pagination and filters

```ruby
orders = client.list_orders(
  offset: 0,
  limit: 25,
  sort: '-createdAt',
  periodStart: '2024-01-01T00:00:00Z',
  periodEnd: '2024-12-31T23:59:59Z'
)
```

# Get specific order details

```ruby
order = client.get_order('order_id_here')
```
