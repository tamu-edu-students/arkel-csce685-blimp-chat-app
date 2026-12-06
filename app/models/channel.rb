class Channel < ApplicationRecord
  validates :name, presence: true, uniqueness: true
  validates :radius, presence: true, numericality: { greater_than: 0 }
  validates :default_ttl, presence: true, numericality: { greater_than: 0 }
  enum :default_ttl_units, { minutes: 1, hours: 60, days: 24 }
  validate :expires_at_in_future

  validates :ecef_x, presence: true
  validates :ecef_y, presence: true
  validates :ecef_z, presence: true

  attr_accessor :delete_after
  attr_accessor :delete_after_units

  belongs_to :user
  has_many :messages, dependent: :destroy

  scope :cleanup_expired, -> {
    where("expires_at IS NOT NULL AND expires_at <= ?", Time.current).delete_all
  }

  scope :within_radius, ->(x, y, z) {
    where(
      "ecef_x BETWEEN (? - radius) AND (? + radius) AND
       ecef_y BETWEEN (? - radius) AND (? + radius) AND
       ecef_z BETWEEN (? - radius) AND (? + radius)",
      x, x, y, y, z, z
    )
    .where(
      "(POW(ecef_x - ?, 2) +
        POW(ecef_y - ?, 2) +
        POW(ecef_z - ?, 2)
      ) <= POW(radius, 2)",
      x, y, z
    ).order(name: :asc)
  }

  def expires_at_in_future
    if expires_at.present? && expires_at <= Time.current
      errors.add(:expires_at, "must be in the future")
    end
  end
end
