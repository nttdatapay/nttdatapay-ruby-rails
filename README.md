# NTT DATA Payment Gateway Integration

Simple integration guide for Atom Payment Gateway in Rails.

## Quick Start

### Step 1: Add Environment Variables

Create `.env` file with Atom credentials:

```bash
ATOM_REQ_ENC_KEY=your_key
ATOM_REQ_SALT=your_salt
ATOM_RES_DEC_KEY=your_key
ATOM_RES_SALT=your_salt
ATOM_RESPONSE_HASH_KEY=your_key
ATOM_MERCHANT_ID=your_merchant_id
ATOM_MERCHANT_PASSWORD=your_password
```

### Step 2: Use the Payment Service

The service is at `app/services/atom_payment_service.rb`

```ruby
# Initiate payment
result = AtomPaymentService.new.create_auth_token(
  amount: "1000",
  email: "user@example.com",
  mobile: "9999999999"
)

# result => { success: true, atomTokenId: "...", txnId: "..." }
```

### Step 3: Handle Atom Callback

Add this route in `config/routes.rb`:

```ruby
post '/payments/atom_response', to: 'payments#atom_response'
```

The controller processes Atom's encrypted response:

```ruby
class PaymentsController < ApplicationController
  def atom_response
    result = AtomPaymentService.new.process_response(params[:encData])
    # Payment successful if result[:success] == true
  end
end
```

### Step 4: Test

```bash
curl -X POST http://localhost:3000/payments/authenticate \
  -H "Content-Type: application/json" \
  -d '{"amount":"100","email":"test@email.com","mobile":"9999999999"}'
```

## API Response

**Success:**
```json
{
  "success": true,
  "atomTokenId": "token123",
  "txnId": "Invoice1234567890"
}
```

**Error:**
```json
{
  "success": false,
  "error": "Error message"
}
```

## ⚠️ Files NOT to Push to GitHub

**NEVER commit these files:**

| File | Reason |
|------|--------|
| `.env` | Contains payment gateway secrets |
| `.env.local` | Local environment overrides |
| `config/master.key` | Rails credentials encryption key |
| `config/credentials.yml.enc` | Encrypted payment credentials |
| `/log/*` | Application logs with sensitive data |
| `/tmp/*` | Temporary runtime files |
| `node_modules/` | Dependencies (use `npm install`) |
| `vendor/bundle/` | Bundled gems (use `bundle install`) |
| `/storage/*` | Uploaded files & databases |

**These are already in `.gitignore` - verify before pushing:**

```bash
git status  # Check for uncommitted files
git diff    # Review all changes before commit
```

---

For complete integration details, refer to `app/services/atom_payment_service.rb`
