# NTT Data Payment Gateway Integration

## Setup

Add Atom credentials to `.env`:

```bash
ATOM_REQ_ENC_KEY=your_key
ATOM_REQ_SALT=your_salt
ATOM_RES_DEC_KEY=your_key
ATOM_RES_SALT=your_salt
ATOM_RESPONSE_HASH_KEY=your_key
ATOM_MERCHANT_ID=your_merchant_id
ATOM_MERCHANT_PASSWORD=your_password
```

## Usage

**Initiate Payment:**
```ruby
result = AtomPaymentService.new.create_auth_token(
  amount: "1000",
  email: "user@example.com",
  mobile: "9999999999"
)
```

**Handle Response:**
```ruby
# In config/routes.rb
post '/payments/atom_response', to: 'payments#atom_response'

# In controller
result = AtomPaymentService.new.process_response(params[:encData])
```

For details, see `app/services/atom_payment_service.rb`
