require "../utils/mixins/pretty_times"
require "./shift_break"

module TandaCLI
  module Models
    struct WorkedShift
      include Utils::Mixins::PrettyTimes

      MAX_SHIFT_LENGTH = 1.day

      def self.from?(api_shift : API::Types::Shift) : WorkedShift?
        return if api_shift.leave_request_id

        shift = new(api_shift)
        shift unless shift.blank?
      end

      @valid_breaks : Array(ShiftBreak)? = nil

      def initialize(@api_shift : API::Types::Shift) : Nil
        @breaks = @api_shift.breaks.map { |api_break| ShiftBreak.new(api_break) }
      end

      delegate :id, :user_id, :date, :status, :start_time, :finish_time, :notes, to: @api_shift

      getter breaks : Array(ShiftBreak)

      def day_of_week : Time::DayOfWeek
        date.day_of_week
      end

      def valid_breaks : Array(ShiftBreak)
        @valid_breaks ||= breaks.select(&.valid?)
      end

      def blank? : Bool
        start_time.nil? && finish_time.nil? && valid_breaks.empty?
      end

      def open? : Bool
        !start_time.nil? && finish_time.nil?
      end

      def ongoing? : Bool
        open? && date.date == Utils::Time.now.date
      end

      def last_event_time : ::Time?
        break_times = breaks.flat_map { |shift_break| [shift_break.start_time, shift_break.finish_time] }
        ([start_time, finish_time] + break_times).compact.max?
      end

      def ongoing_break? : Bool
        valid_breaks.any?(&.ongoing?)
      end
    end
  end
end
