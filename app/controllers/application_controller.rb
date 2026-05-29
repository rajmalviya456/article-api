# frozen_string_literal: true

# Base controller for all API endpoints.
#
# Rate limiting is opt-in per controller via the +rate_limit+ class macro. Controllers
# that never call +rate_limit+ are not throttled. Child controllers configure the
# maximum requests allowed per time window and scope enforcement to specific actions
# using standard Rails +only+ and +except+ options on +before_action+.
#
# == Example
#
#   class Api::V1::FeedController < ApplicationController
#     rate_limit max_requests: 30, window_seconds: 60, only: [:index]
#   end
#
# @see RateLimiter
# @see Api::V1::FeedController
class ApplicationController < ActionController::API
  class_attribute :rate_limit_max_requests, default: 30
  class_attribute :rate_limit_window_seconds, default: 60

  class << self
    # Registers +enforce_rate_limit!+ with per-controller limits and action filters.
    #
    # @param max_requests [Integer] requests allowed per client IP within the window
    # @param window_seconds [Integer] fixed window size in seconds (Redis bucket TTL)
    # @param only [Symbol, Array<Symbol>, nil] actions to throttle (+before_action+ +only+)
    # @param except [Symbol, Array<Symbol>, nil] actions to skip (+before_action+ +except+)
    def rate_limit(max_requests: 30, window_seconds: 60, only: nil, except: nil)
      self.rate_limit_max_requests = max_requests
      self.rate_limit_window_seconds = window_seconds

      before_action :enforce_rate_limit!, only: only, except: except
    end
  end

  private

  def enforce_rate_limit!
    rate_limiter.check!(request.remote_ip)
  rescue RateLimiter::RateLimitExceeded
    response.set_header("Retry-After", rate_limiter.retry_after_seconds.to_s)
    render json: { error: "Rate limit exceeded. Try again later." }, status: :too_many_requests
  end

  def rate_limiter
    @rate_limiter ||= RateLimiter.new(
      limit: self.class.rate_limit_max_requests,
      window_seconds: self.class.rate_limit_window_seconds
    )
  end
end
