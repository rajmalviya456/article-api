# frozen_string_literal: true

# Base controller for all API endpoints.
#
# Rate limiting is opt-in per controller via the +rate_limit+ class macro. Call
# +rate_limit+ once or many times to attach different limits to different actions.
# Controllers that never call +rate_limit+ are not throttled.
#
# == Single rule
#
#   rate_limit max_requests: 30, window_seconds: 60, only: [:index]
#
# == Multiple rules on one controller
#
#   rate_limit max_requests: 30, window_seconds: 60,  only: [:index]
#   rate_limit max_requests: 5,  window_seconds: 300, only: [:create]
#
# @see RateLimiter
# @see Api::V1::FeedController
class ApplicationController < ActionController::API
  class_attribute :rate_limit_rules, default: []
  class_attribute :rate_limit_callback_registered, default: false

  class << self
    # Appends a rate-limit rule and registers +enforce_rate_limit!+ once.
    #
    # Each call adds an independent rule (limit, window, +only+/+except+). On each
    # request, the first matching rule for +action_name+ is applied. Rules use
    # separate Redis counter namespaces so limits do not share counters.
    #
    # @param max_requests [Integer] requests allowed per client IP within the window
    # @param window_seconds [Integer] fixed window size in seconds (Redis bucket TTL)
    # @param only [Symbol, Array<Symbol>, nil] actions to throttle (+before_action+ +only+)
    # @param except [Symbol, Array<Symbol>, nil] actions to skip (+before_action+ +except+)
    def rate_limit(max_requests: 30, window_seconds: 60, only: nil, except: nil)
      self.rate_limit_rules = rate_limit_rules + [
        {
          max_requests: max_requests,
          window_seconds: window_seconds,
          only: normalize_action_filter(only),
          except: normalize_action_filter(except)
        }
      ]

      return if rate_limit_callback_registered

      before_action :enforce_rate_limit!
      self.rate_limit_callback_registered = true
    end

    private

    def normalize_action_filter(value)
      return [] if value.blank?

      Array(value).map(&:to_sym)
    end
  end

  private

  def enforce_rate_limit!
    rule = rate_limit_rule_for_action
    return unless rule

    limiter = RateLimiter.new(
      limit: rule[:max_requests],
      window_seconds: rule[:window_seconds],
      namespace: rate_limit_namespace(rule)
    )

    limiter.check!(request.remote_ip)
  rescue RateLimiter::RateLimitExceeded
    response.set_header("Retry-After", limiter.retry_after_seconds.to_s)
    render json: { error: "Rate limit exceeded. Try again later." }, status: :too_many_requests
  end

  def rate_limit_rule_for_action
    self.class.rate_limit_rules.find { |rule| rate_limit_applies_to_action?(rule) }
  end

  def rate_limit_applies_to_action?(rule)
    action = action_name.to_sym

    if rule[:only].present?
      return rule[:only].include?(action)
    end

    if rule[:except].present?
      return rule[:except].exclude?(action)
    end

    true
  end

  def rate_limit_namespace(rule)
    [
      rule[:max_requests],
      rule[:window_seconds],
      rule[:only].join("-"),
      rule[:except].join("-")
    ].join(":")
  end
end
