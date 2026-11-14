defmodule Networth.MailTest do
  use Networth.DataCase

  setup do
    for key <- [:mail, :mail_req] do
      value = Application.get_env(:networth, key)
      on_exit(fn -> Application.put_env(:networth, key, value) end)
    end

    Application.put_env(:networth, :mail, {:resend, "re_test", "networth <login@test.com>"})
    Application.put_env(:networth, :mail_req, plug: {Req.Test, Networth.Mail}, retry: false)
    :ok
  end

  defp resend(status) do
    test = self()

    Req.Test.stub(Networth.Mail, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test, {:resend, Plug.Conn.get_req_header(conn, "authorization"), Jason.decode!(body)})
      conn |> Plug.Conn.put_status(status) |> Req.Test.json(%{id: "m-1"})
    end)
  end

  test "the code goes through Resend in the person's language, and only then is kept" do
    resend(200)
    assert :ok = Auth.send_code(%{"email" => "nina@test.com", "language" => "ru"}, {10, 0, 0, 1})

    assert_received {:resend, ["Bearer re_test"], mail}
    assert %{"from" => "networth <login@test.com>", "to" => ["nina@test.com"]} = mail
    [code] = Regex.run(~r/\d{6}/, mail["subject"])
    assert mail["subject"] =~ "код для входа"
    assert mail["text"] =~ code

    assert {:ok, %{created: true}} =
             Auth.sign_in_with_code(%{"email" => "nina@test.com", "code" => code, "name" => "N"})
  end

  @tag capture_log: true
  test "a mail the service refused is said so, and no code is kept" do
    resend(500)

    assert {:error, :mail_failed} =
             Auth.send_code(%{"email" => "nina@test.com"}, {10, 0, 0, 1})

    assert_received {:resend, _, %{"subject" => subject}}
    assert subject =~ "sign-in code"
    assert %{n: 0} = DB.one("SELECT count(*) AS n FROM email_codes")
  end
end
