# frozen_string_literal: true

module BillingOperations
  # Resolves a persisted operation's slices in its stored cycle without changing its identity.
  class ResolveSegmentsService < BaseService
    Result = BaseResult[:billing_segments]

    def initialize(operation:, pricing_units_by_code: nil)
      @operation = operation
      @pricing_units_by_code = pricing_units_by_code
      super
    end

    def call
      result.billing_segments = operation.segments.filter_map do |row|
        if operation.contract_rate_card.product.fixed? && (row.units.nil? || (operation.units_change? && row.prepaid_units.nil?))
          return result.single_validation_failure!(field: :operation, error_code: "missing_saved_units")
        end
        next if row.prepaid_units && row.units <= row.prepaid_units

        BillingSegments::BuildService.call!(
          contract_rate_card: operation.contract_rate_card, rate_card_rate: row.rate_card_rate, rate_override: row.rate_override,
          started_at: row.started_at, ended_at: row.ended_at, cycle_started_at: operation.target_cycle_started_at,
          billing_at: operation.billing_at, proration_ratio: row.proration_ratio, pricing_units_by_code:,
          units: row.units, units_intervals: row.units_intervals, prepaid_units: row.prepaid_units
        ).billing_segment
      end
      result
    rescue BaseService::FailedResult => error
      result.fail_with_error!(error)
    end

    private

    attr_reader :operation, :pricing_units_by_code
  end
end
