defmodule Bonfire.Mailer.SwooshTest do
  # Use the module
  use ExUnit.Case, async: false

  # bucket this into the backend CI leg: bare `ExUnit.Case` skips the tag the extension case templates apply, so without it this also runs in the federation job catch-all
  @moduletag :backend
  use Untangle

  import Swoosh.TestAssertions

  setup do
    Process.put([:bonfire_mailer, Bonfire.Mailer, :mailer_behaviour], Bonfire.Mailer.Swoosh)
    on_exit(fn -> Process.delete([:bonfire_mailer, Bonfire.Mailer, :mailer_behaviour]) end)
  end

  test "sending doesn't write the mail password to the log" do
    original = Application.get_env(:bonfire_mailer, Bonfire.Mailer.Swoosh, [])
    level = Logger.level()

    on_exit(fn ->
      Application.put_env(:bonfire_mailer, Bonfire.Mailer.Swoosh, original)
      Logger.configure(level: level)
    end)

    Application.put_env(
      :bonfire_mailer,
      Bonfire.Mailer.Swoosh,
      Keyword.put(original, :auth, username: "someone", password: "not-for-the-log")
    )

    Logger.configure(level: :info)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        {:ok, _} = Bonfire.Mailer.send_app_feedback("Hello", "test", mode: :now)
      end)

    refute log =~ "not-for-the-log"
  end

  test "sending writes the subject to the log but not the text, which can hold a sign-in link" do
    level = Logger.level()
    on_exit(fn -> Logger.configure(level: level) end)
    Logger.configure(level: :info)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        {:ok, _} =
          Bonfire.Mailer.new()
          |> Bonfire.Mailer.subject("Your sign-in link")
          |> Bonfire.Mailer.text_body("http://localhost/token-in-the-text")
          |> Bonfire.Mailer.html_body("<a href='http://localhost/token-in-the-html'>Sign in</a>")
          |> Bonfire.Mailer.send_now("someone@example.local")
      end)

    assert log =~ "Your sign-in link"
    refute log =~ "token-in-the-text"
    refute log =~ "token-in-the-html"
  end

  test "standard integration works" do
    debug(Bonfire.Mailer.RuntimeConfig.mailer())

    debug(
      Bonfire.Common.Config.get_for_process([:bonfire_mailer, Bonfire.Mailer, :mailer_behaviour])
    )

    {:ok, email} = Bonfire.Mailer.send_app_feedback("Hello, Avengers!", "test", mode: :now)

    # assert a specific email was sent
    # assert_email_sent(email)

    # assert an email with specific field(s) was sent
    # derive the app name from config (like `send_app_feedback` does) so this passes on any flavour/instance_name
    assert_email_sent(subject: "Hello, Avengers! - #{Bonfire.Mailer.app_name()} feedback")

    # assert an email that satisfies a condition
    # assert_email_sent(fn email ->
    # assert length(email.to) == 2
    # end)
  end

  #  how to wait for the async to be done before asserting?
  @tag :todo
  test "async integration works" do
    debug(Bonfire.Mailer.RuntimeConfig.mailer())

    debug(
      Bonfire.Common.Config.get_for_process([:bonfire_mailer, Bonfire.Mailer, :mailer_behaviour])
    )

    {:ok, email} = Bonfire.Mailer.send_app_feedback("Hello, Avengers!", "test", mode: :async)

    # assert an email with specific field(s) was sent
    assert_email_sent(subject: "test - #{Bonfire.Mailer.app_name()} Hello, Avengers!")
  end
end
