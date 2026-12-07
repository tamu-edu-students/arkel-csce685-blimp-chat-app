require 'rails_helper'

# spec courtesy of Claude

RSpec.describe Channel, type: :model do
  let(:user) do
    User.create!(email: 'user@tamu.edu', display_name: 'Test User', provider: 'google_oauth2', uid: '12345')
  end

  # College Station, TX (ECEF meters)
  let(:x) { -606_693.0 }
  let(:y) { -5_459_887.0 }
  let(:z) { 3_229_843.0 }

  def build_channel(attrs = {})
    Channel.new({
      name: 'Study Room',
      radius: 500,
      default_ttl: 30,
      ecef_x: x,
      ecef_y: y,
      ecef_z: z,
      user: user
    }.merge(attrs))
  end

  describe 'validations' do
    it 'is valid with valid attributes' do
      expect(build_channel).to be_valid
    end

    it 'requires a name' do
      channel = build_channel(name: '')
      expect(channel).not_to be_valid
      expect(channel.errors[:name]).to include("can't be blank")
    end

    it 'requires a unique name' do
      build_channel(name: 'Taken').save!
      duplicate = build_channel(name: 'Taken')
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:name]).to include('has already been taken')
    end

    it 'requires a positive radius' do
      expect(build_channel(radius: 0)).not_to be_valid
      expect(build_channel(radius: -10)).not_to be_valid
      expect(build_channel(radius: nil)).not_to be_valid
    end

    it 'requires a positive default_ttl' do
      expect(build_channel(default_ttl: 0)).not_to be_valid
      expect(build_channel(default_ttl: nil)).not_to be_valid
    end

    %i[ecef_x ecef_y ecef_z].each do |coord|
      it "requires #{coord}" do
        channel = build_channel(coord => nil)
        expect(channel).not_to be_valid
        expect(channel.errors[coord]).to include("can't be blank")
      end
    end

    it 'requires a user' do
      expect(build_channel(user: nil)).not_to be_valid
    end

    describe 'expires_at' do
      it 'is valid when nil' do
        expect(build_channel(expires_at: nil)).to be_valid
      end

      it 'is valid when in the future' do
        expect(build_channel(expires_at: 1.hour.from_now)).to be_valid
      end

      it 'is invalid when in the past' do
        channel = build_channel(expires_at: 1.minute.ago)
        expect(channel).not_to be_valid
        expect(channel.errors[:expires_at]).to include('must be in the future')
      end
    end
  end

  describe 'default_ttl_units' do
    it 'defaults to minutes' do
      expect(Channel.new.default_ttl_units).to eq('minutes')
    end

    it 'maps unit names to minutes' do
      expect(Channel.default_ttl_units).to eq('minutes' => 1, 'hours' => 60, 'days' => 1440)
    end
  end

  describe '#distance_to' do
    it 'returns the 3D euclidean distance in meters' do
      channel = build_channel(ecef_x: 0, ecef_y: 0, ecef_z: 0)
      expect(channel.distance_to(3, 4, 0)).to eq(5.0)
    end

    it 'returns 0 for the channel center' do
      expect(build_channel.distance_to(x, y, z)).to eq(0.0)
    end
  end

  describe '.cleanup_expired' do
    it 'deletes expired channels and keeps the rest' do
      expired = build_channel(name: 'Expired').tap(&:save!)
      expired.update_column(:expires_at, 1.hour.ago) # bypass the future-only validation
      future = build_channel(name: 'Future', expires_at: 1.hour.from_now).tap(&:save!)
      forever = build_channel(name: 'Forever', expires_at: nil).tap(&:save!)

      Channel.cleanup_expired

      expect(Channel.exists?(expired.id)).to be(false)
      expect(Channel.exists?(future.id)).to be(true)
      expect(Channel.exists?(forever.id)).to be(true)
    end
  end

  describe '.within_radius' do
    let!(:channel) { build_channel(name: 'Nearby', radius: 500).tap(&:save!) }

    it 'includes a channel when the point is inside its radius' do
      expect(Channel.within_radius(x + 100, y, z)).to include(channel)
    end

    it 'includes a channel when the point is exactly at its center' do
      expect(Channel.within_radius(x, y, z)).to include(channel)
    end

    it 'excludes a channel when the point is outside its radius' do
      expect(Channel.within_radius(x + 1000, y, z)).not_to include(channel)
    end

    it 'excludes points inside the bounding box but outside the sphere' do
      # ~(400, 400, 0) away is ~566m: inside the cube of side 2*500, outside the sphere
      expect(Channel.within_radius(x + 400, y + 400, z)).not_to include(channel)
    end

    it "uses each channel's own radius" do
      small = build_channel(name: 'Small', radius: 50).tap(&:save!)
      results = Channel.within_radius(x + 100, y, z)
      expect(results).to include(channel)
      expect(results).not_to include(small)
    end
  end
end
