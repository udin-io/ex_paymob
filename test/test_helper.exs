Mox.defmock(ExPaymob.HttpClientMock, for: ExPaymob.HttpClient)

Application.put_env(:ex_paymob, :http_client, ExPaymob.HttpClientMock)
Application.put_env(:ex_paymob, :secret_key, "test_secret_key")
Application.put_env(:ex_paymob, :public_key, "test_public_key")
Application.put_env(:ex_paymob, :hmac_secret, "test_hmac_secret")
Application.put_env(:ex_paymob, :region, :egypt)

ExUnit.start()
