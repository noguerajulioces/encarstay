module Harness
  def self.table_name_prefix
    "harness_"
  end

  def self.without_query_logging
    logger = ActiveRecord::Base.logger
    return yield unless logger&.debug?

    logger.silence(Logger::INFO) { yield }
  end
end
