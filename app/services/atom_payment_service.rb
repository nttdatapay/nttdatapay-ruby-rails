require "net/http"
require "uri"
require "openssl"
require "json"
require "securerandom"
require "time"

class AtomPaymentService
  class Error < StandardError; end

  def initialize
    @request_key = required_env("ATOM_REQ_ENC_KEY")
    @request_salt = required_env("ATOM_REQ_SALT")
    @response_key = required_env("ATOM_RES_DEC_KEY")
    @response_salt = required_env("ATOM_RES_SALT")
    @response_hash_key = required_env("ATOM_RESPONSE_HASH_KEY")
    @merchant_id = required_env("ATOM_MERCHANT_ID")
    @merchant_password = required_env("ATOM_MERCHANT_PASSWORD")
    @product_id = ENV.fetch("ATOM_PRODUCT_ID", "NSE")
    @auth_url = ENV.fetch("ATOM_AUTH_URL", "https://caller.atomtech.in/ots/aipay/auth")
    @environment = ENV.fetch("ATOM_ENVIRONMENT", "uat")
  end

  def create_auth_token(amount:, email:, mobile:)
    txn_id = "Invoice#{Time.now.to_i}#{SecureRandom.hex(3)}"
    txn_date = Time.now.strftime("%Y-%m-%d %H:%M:%S")

    payload = {
      payInstrument: {
        headDetails: { version: "OTSv1.1", api: "AUTH", platform: "FLASH" },
        merchDetails: {
          merchId: @merchant_id, userId: "", password: @merchant_password,
          merchTxnId: txn_id, merchTxnDate: txn_date
        },
        payDetails: {
          amount: amount.to_s, product: @product_id,
          custAccNo: "213232323", txnCurrency: "INR"
        },
        custDetails: { custEmail: email, custMobile: mobile },
        extras: { udf1: "udf1", udf2: "udf2", udf3: "udf3", udf4: "udf4", udf5: "udf5" }
      }
    }

    form = URI.encode_www_form(encData: encrypt(JSON.generate(payload), @request_key, @request_salt),
                               merchId: @merchant_id)
    uri = URI(@auth_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 15
    http.read_timeout = 30
    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/x-www-form-urlencoded"
    request["Cache-Control"] = "no-cache"
    request.body = form
    response = http.request(request)

    raise Error, "Atom AUTH returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    fields = URI.decode_www_form(response.body).to_h
    encrypted_response = fields["encData"]
    raise Error, "Atom AUTH response did not contain encData" if encrypted_response.blank?

    decoded = JSON.parse(decrypt(encrypted_response, @response_key, @response_salt))
    status = decoded.dig("responseDetails", "txnStatusCode")
    unless status == "OTS0000" && decoded["atomTokenId"].present?
      raise Error, "Atom AUTH was unsuccessful (status: #{status || 'unknown'})"
    end

    {
      success: true,
      atomTokenId: decoded["atomTokenId"],
      txnId: txn_id,
      merchId: @merchant_id,
      environment: @environment
    }
  rescue JSON::ParserError, OpenSSL::Cipher::CipherError, ArgumentError => e
    raise Error, "Unable to parse/decrypt Atom response: #{e.message}"
  end

  def process_response(encrypted_data)
    raise Error, "Missing encData" if encrypted_data.blank?

    decoded = JSON.parse(decrypt(encrypted_data, @response_key, @response_salt))
    instrument = decoded.values.first
    raise Error, "Unexpected Atom response structure" unless instrument.is_a?(Hash)

    expected = generate_signature(instrument)
    received = instrument.dig("payDetails", "signature").to_s
    unless secure_compare(expected, received)
      raise Error, "Atom response signature mismatch"
    end

    status = instrument.dig("responseDetails", "statusCode")
    {
      success: status == "OTS0000",
      message: status == "OTS0000" ? "Transaction successful" : "Transaction failed",
      response: decoded
    }
  rescue JSON::ParserError, OpenSSL::Cipher::CipherError, ArgumentError, KeyError, NoMethodError => e
    raise Error, "Invalid Atom response: #{e.message}"
  end

  private

  def required_env(name)
    ENV.fetch(name) { raise Error, "Missing environment variable #{name}" }
  end

  # Matches the Node.js sample: PBKDF2-HMAC-SHA512, 65,536 iterations,
  # 32-byte key, AES-256-CBC, and IV bytes 0..15.
  def derived_key(password, salt)
    OpenSSL::PKCS5.pbkdf2_hmac(password, salt, 65_536, 32, "sha512")
  end

  def cipher_iv
    (0..15).to_a.pack("C*")
  end

  def encrypt(plain_text, password, salt)
    cipher = OpenSSL::Cipher.new("aes-256-cbc")
    cipher.encrypt
    cipher.key = derived_key(password, salt)
    cipher.iv = cipher_iv
    (cipher.update(plain_text) + cipher.final).unpack1("H*")
  end

  def decrypt(hex_text, password, salt)
    encrypted = [hex_text].pack("H*")
    raise Error, "Invalid encrypted response" if encrypted.empty?

    cipher = OpenSSL::Cipher.new("aes-256-cbc")
    cipher.decrypt
    cipher.key = derived_key(password, salt)
    cipher.iv = cipher_iv
    cipher.update(encrypted) + cipher.final
  end

  def generate_signature(data)
    details = data.fetch("merchDetails")
    payment = data.fetch("payDetails")
    response = data.fetch("responseDetails")
    mode = data.fetch("payModeSpecificData")
    signature_string =
      details.fetch("merchId").to_s +
      payment.fetch("atomTxnId").to_s +
      details.fetch("merchTxnId").to_s +
      format("%.2f", payment.fetch("totalAmount").to_f) +
      response.fetch("statusCode").to_s +
      mode.fetch("subChannel").fetch(0).to_s +
      mode.fetch("bankDetails").fetch("bankTxnId").to_s

    OpenSSL::HMAC.hexdigest("SHA512", @response_hash_key, signature_string)
  end

  def secure_compare(a, b)
    return false unless a.bytesize == b.bytesize
    OpenSSL.fixed_length_secure_compare(a, b)
  end
end
