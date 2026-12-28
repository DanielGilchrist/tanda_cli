require "./spec_helper"

describe TandaCLI::Commands::ClockIn::Finish do
  it "clocks out successfully when clocked in" do
    ClockInSpecHelper.stub_shifts(ClockInSpecHelper.clocked_in_shift)
    ClockInSpecHelper.stub_clockin_success

    context = run(["clockin", "finish"])

    context.stdout.to_s.should eq("Success: You are now clocked out! (1 | Test Organisation)\n")
    context.stderr.to_s.should be_empty
  end

  it "clocks out after midnight when the shift started yesterday" do
    finish = Time.local(2026, 2, 18, 2, 0)
    travel_to(finish) do
      shift = ShiftBuilder.build_shift(id: 1, start: Time.local(2026, 2, 17, 22, 0))
      ClockInSpecHelper.stub_shifts_by_date({
        "2026-02-18" => ClockInSpecHelper.no_shifts,
        "2026-02-17" => [shift].to_json,
      })
      clock_out = WebMock.stub(:post, endpoint("/clockins"))
        .with(body: {time: finish.to_unix.to_s, type: "finish", user_id: "1", mobile_clockin: "true"}.to_json)
        .to_return(status: 200, body: "{}")

      context = run(["clockin", "finish"])

      context.stderr.to_s.should be_empty
      context.stdout.to_s.should eq("Success: You are now clocked out! (1 | Test Organisation)\n")
      clock_out.calls.should eq(1)
    end
  end

  it "still requires an overnight break to finish before clocking out" do
    travel_to(Time.local(2026, 2, 18, 2, 0)) do
      shift = ShiftBuilder.build_shift(id: 1, start: Time.local(2026, 2, 17, 22, 0), break_start: Time.local(2026, 2, 17, 23, 50))
      ClockInSpecHelper.stub_shifts_by_date({
        "2026-02-18" => ClockInSpecHelper.no_shifts,
        "2026-02-17" => [shift].to_json,
      })

      context = run(["clockin", "finish"])

      context.stderr.to_s.should eq("Error: You need to finish your break before clocking out!\n")
    end
  end

  it "does not pick up an unfinished shift from 24 hours ago" do
    travel_to(Time.local(2026, 2, 18, 2, 0)) do
      shift = ShiftBuilder.build_shift(id: 1, start: Time.local(2026, 2, 17, 2, 0))
      ClockInSpecHelper.stub_shifts_by_date({
        "2026-02-18" => ClockInSpecHelper.no_shifts,
        "2026-02-17" => [shift].to_json,
      })

      context = run(["clockin", "finish"])

      context.stderr.to_s.should eq("Error: You haven't clocked in yet!\n")
    end
  end

  it "ignores an older missed clock-out when yesterday's last shift finished" do
    travel_to(Time.local(2026, 2, 18, 2, 0)) do
      missed = ShiftBuilder.build_shift(id: 1, start: Time.local(2026, 2, 17, 9, 0))
      closed = ShiftBuilder.build_shift(id: 2, start: Time.local(2026, 2, 17, 18, 0), finish: Time.local(2026, 2, 17, 22, 0))
      ClockInSpecHelper.stub_shifts_by_date({
        "2026-02-18" => ClockInSpecHelper.no_shifts,
        "2026-02-17" => [closed, missed].to_json,
      })

      context = run(["clockin", "finish"])

      context.stderr.to_s.should eq("Error: You haven't clocked in yet!\n")
    end
  end

  it "does not look back when there is already a completed shift today" do
    travel_to(Time.local(2026, 2, 17, 10, 0)) do
      ClockInSpecHelper.stub_shifts_by_date({"2026-02-17" => ClockInSpecHelper.clocked_out_shift})

      context = run(["clockin", "finish"])

      context.stderr.to_s.should eq("Error: You haven't clocked in yet!\n")
    end
  end

  it "errors when not clocked in" do
    ClockInSpecHelper.stub_shifts(ClockInSpecHelper.no_shifts)

    context = run(["clockin", "finish"])

    context.stderr.to_s.should eq("Error: You haven't clocked in yet!\n")
    context.stdout.to_s.should be_empty
  end

  it "errors when on break" do
    ClockInSpecHelper.stub_shifts(ClockInSpecHelper.on_break_shift)

    context = run(["clockin", "finish"])

    context.stderr.to_s.should eq("Error: You need to finish your break before clocking out!\n")
    context.stdout.to_s.should be_empty
  end

  it "updates the existing open shift when clocking out on a previous day" do
    travel_to(Time.local(2026, 2, 18, 10, 0)) do
      ClockInSpecHelper.stub_shifts(ClockInSpecHelper.clocked_in_shift)
      ClockInSpecHelper.stub_shift_update(1, {finish: Time.local(2026, 2, 17, 17, 30).to_unix}.to_json)

      context = run(["clockin", "finish", "--at", "5:30pm", "--date", "yesterday"])

      context.stdout.to_s.should eq("Success: Clock out recorded at 5:30 pm (Tuesday, 17 Feb 2026)! (1 | Test Organisation)\n")
      context.stderr.to_s.should be_empty
    end
  end
end
