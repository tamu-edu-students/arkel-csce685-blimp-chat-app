class Message < ApplicationRecord
  belongs_to :user
  belongs_to :channel, optional: true


  # Constants - Fixed visibility radius per US4.1
  VISIBILITY_radius = 500

  # Validations
  validates :body, presence: true
  validates :ecef_x, presence: true
  validates :ecef_y, presence: true
  validates :ecef_z, presence: true

  attribute :delete_after, :float
  attribute :delete_after_units, :integer
  enum :delete_after_units, { minutes: 1, hours: 60, days: 24 * 60 }, prefix: :delete_after

  validates :expires_at, presence: true, if: -> { expires_at.present? && expires_at > Time.current }

  has_many_attached :images do |attachable|
    attachable.variant :thumb, resize_to_limit: [ 150, 150 ], preprocessed: true
  end

  # Callbacks
  before_save :strip_body_whitespace

  # Instance method: Calculate Euclidean distance to a point (in meters)
  # ECEF coordinates are already in meters, so this is straightforward 3D distance
  def distance_to(x, y, z)
    Math.sqrt(
      (ecef_x - x)**2 +
      (ecef_y - y)**2 +
      (ecef_z - z)**2
    )
  end

  scope :cleanup_expired, -> {
    where("expires_at IS NOT NULL AND expires_at <= ?", Time.current).destroy_all
    ActiveStorage::Blob.unattached.find_each(&:purge_later)
  }

  # Class method (scope): Find messages within FIXED 500m radius
  # Radius is not configurable per requirements (US4.1)
  scope :global_within_radius, ->(x, y, z) {
    radius = VISIBILITY_radius

    # Bounding box optimization: filter candidates before expensive sqrt
    where(
      "channel_id IS NULL"
    )
    .where(
      "ecef_x BETWEEN ? AND ? AND
       ecef_y BETWEEN ? AND ? AND
       ecef_z BETWEEN ? AND ?",
      x - radius, x + radius,
      y - radius, y + radius,
      z - radius, z + radius
    )
    # Add WHERE clause to filter by exact distance
    .where(
      "(
        POW(ecef_x - ?, 2) +
        POW(ecef_y - ?, 2) +
        POW(ecef_z - ?, 2)
      ) <= ?",
      x.to_f, y.to_f, z.to_f, radius**2
    )
    # Calculate exact distance and add as 'distance' attribute
    .select(
      "messages.*",
      "SQRT(
        POW(ecef_x - #{x.to_f}, 2) +
        POW(ecef_y - #{y.to_f}, 2) +
        POW(ecef_z - #{z.to_f}, 2)
      ) AS distance"
    )
    # Order by most recent first
    .order(created_at: :desc)
  }

  scope :within_channel, ->(channel, x, y, z) {
    channel_id = channel.respond_to?(:id) ? channel.id : channel

    selected = where(channel_id: channel_id)

    if x && y && z
      selected = selected.select(
        "messages.*",
        "SQRT(
          POW(ecef_x - #{x.to_f}, 2) +
          POW(ecef_y - #{y.to_f}, 2) +
          POW(ecef_z - #{z.to_f}, 2)
        ) AS distance"
      )
    end

    selected.order(created_at: :desc)
  }

  private

  def strip_body_whitespace
    return unless body.present?

    # Strip all leading/trailing whitespace (including newlines)
    # Collapse multiple newlines/whitespace to single spaces
    cleaned = body.strip
    cleaned = cleaned.gsub(/\r\n|\r|\n/, " ") # Replace all newlines with spaces
    cleaned = cleaned.gsub(/\s+/, " ")         # Collapse multiple spaces to one
    self.body = cleaned.strip
  end
end
