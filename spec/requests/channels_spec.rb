require 'rails_helper'

# spec courtesy of Claude

RSpec.describe "Channels", type: :request do
  let!(:user) do
    User.create!(email: 'user@tamu.edu', display_name: 'Test User', provider: 'google_oauth2', uid: '12345')
  end
  let(:other_user) do
    User.create!(email: 'other@tamu.edu', display_name: 'Other User', provider: 'google_oauth2', uid: '67890')
  end

  # College Station, TX (ECEF meters)
  let(:location) { { ecef_x: -606_693.0, ecef_y: -5_459_887.0, ecef_z: 3_229_843.0 } }

  def login_user
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: 'google_oauth2',
      uid: '12345',
      info: { email: 'user@tamu.edu', name: 'Test User', image: nil }
    )
    get '/auth/google_oauth2/callback'
  end

  def create_channel(owner: user, **attrs)
    Channel.create!({
      name: "Channel #{SecureRandom.hex(3)}",
      radius: 500,
      default_ttl: 30,
      ecef_x: location[:ecef_x],
      ecef_y: location[:ecef_y],
      ecef_z: location[:ecef_z],
      user: owner
    }.merge(attrs))
  end

  let(:valid_channel_params) do
    {
      name: 'Library Study Group',
      radius: 500,
      default_ttl: 30,
      default_ttl_units: 'minutes',
      delete_after: 1,
      delete_after_units: 'days'
    }
  end

  describe "POST /channels" do
    context "when user is logged in" do
      before { login_user }

      context "with valid params and location" do
        it "creates a channel owned by the current user" do
          expect {
            post channels_path, params: { channel: valid_channel_params }.merge(location)
          }.to change(Channel, :count).by(1)

          channel = Channel.last
          expect(channel.name).to eq('Library Study Group')
          expect(channel.user).to eq(user)
          expect(channel.radius).to eq(500)
          expect(channel.default_ttl).to eq(30)
          expect(channel.default_ttl_units).to eq('minutes')
        end

        it "stores the location on the channel" do
          post channels_path, params: { channel: valid_channel_params }.merge(location)

          channel = Channel.last
          expect(channel.ecef_x).to be_within(1.0).of(location[:ecef_x])
          expect(channel.ecef_y).to be_within(1.0).of(location[:ecef_y])
          expect(channel.ecef_z).to be_within(1.0).of(location[:ecef_z])
        end

        it "converts lat/lon to ECEF coordinates" do
          post channels_path, params: { channel: valid_channel_params, lat: 34.729847, lon: -86.5859011 }

          channel = Channel.last
          expect(channel.ecef_x).to be_within(1.0).of(312_503)
          expect(channel.ecef_y).to be_within(1.0).of(-5_238_246)
          expect(channel.ecef_z).to be_within(1.0).of(3_613_276)
        end

        it "redirects to the new channel with a notice" do
          post channels_path, params: { channel: valid_channel_params }.merge(location)

          expect(response).to redirect_to(channel_path(Channel.last))
          expect(flash[:notice]).to eq("Channel created successfully.")
        end

        # Regression test: the unit was previously "days".to_f == 0.0, so
        # expires_at was "now" and every save failed validation.
        { 'minutes' => 1, 'hours' => 60, 'days' => 1440 }.each do |unit, minutes|
          it "sets expires_at correctly for delete_after_units=#{unit}" do
            post channels_path, params: {
              channel: valid_channel_params.merge(delete_after: 2, delete_after_units: unit)
            }.merge(location)

            expect(Channel.last.expires_at).to be_within(1.minute).of(Time.current + (2 * minutes).minutes)
          end
        end

        it "redirects to return_to when it is a local path" do
          post channels_path, params: { channel: valid_channel_params, return_to: '/my_channels' }.merge(location)

          expect(response).to redirect_to('/my_channels')
        end

        it "ignores return_to pointing at another host" do
          post channels_path, params: { channel: valid_channel_params, return_to: 'http://evil.example.com/' }.merge(location)

          expect(response).to redirect_to(channel_path(Channel.last))
        end
      end

      context "with invalid params" do
        it "does not create a channel when the name is blank" do
          expect {
            post channels_path, params: { channel: valid_channel_params.merge(name: '') }.merge(location)
          }.not_to change(Channel, :count)

          expect(response).to redirect_to(chat_path)
          expect(flash[:alert]).to include("Name can't be blank")
        end

        it "does not create a channel with a duplicate name" do
          create_channel(name: 'Library Study Group')

          expect {
            post channels_path, params: { channel: valid_channel_params }.merge(location)
          }.not_to change(Channel, :count)

          expect(flash[:alert]).to include("Name has already been taken")
        end

        it "does not create a channel with a non-positive radius" do
          expect {
            post channels_path, params: { channel: valid_channel_params.merge(radius: 0) }.merge(location)
          }.not_to change(Channel, :count)

          expect(response).to redirect_to(chat_path)
        end

        it "does not create a channel without location data" do
          expect {
            post channels_path, params: { channel: valid_channel_params }
          }.not_to change(Channel, :count)

          expect(response).to redirect_to(chat_path)
          expect(flash[:alert]).to include("can't be blank")
        end

        it "redirects to return_to on failure when provided" do
          post channels_path, params: {
            channel: valid_channel_params.merge(name: ''),
            return_to: '/my_channels'
          }.merge(location)

          expect(response).to redirect_to('/my_channels')
        end
      end
    end

    context "when user is not logged in" do
      it "redirects to root and creates nothing" do
        expect {
          post channels_path, params: { channel: valid_channel_params }.merge(location)
        }.not_to change(Channel, :count)

        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe "GET /channels/new" do
    it "redirects to root when not logged in" do
      get new_channel_path
      expect(response).to redirect_to(root_path)
    end

    it "renders the form when logged in" do
      login_user
      get new_channel_path, params: location
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /channels/:id" do
    let!(:channel) { create_channel(name: 'Visible Channel') }

    it "redirects to root when not logged in" do
      get channel_path(channel)
      expect(response).to redirect_to(root_path)
    end

    context "when logged in" do
      before { login_user }

      it "renders with location data" do
        get channel_path(channel), params: location
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Visible Channel')
      end

      it "renders without location data" do
        get channel_path(channel)
        expect(response).to have_http_status(:success)
      end
    end
  end

  describe "DELETE /channels/:id" do
    before { login_user }

    it "lets the owner delete their channel" do
      channel = create_channel

      expect {
        delete channel_path(channel), params: { return_to: '/my_channels' }
      }.to change(Channel, :count).by(-1)

      expect(response).to redirect_to('/my_channels')
      expect(flash[:notice]).to eq("Channel deleted successfully.")
    end

    it "does not let another user delete the channel" do
      channel = create_channel(owner: other_user)

      expect {
        delete channel_path(channel)
      }.not_to change(Channel, :count)

      expect(response).to redirect_to(channel_path(channel))
      expect(flash[:alert]).to eq("You are not authorized to delete this channel.")
    end
  end

  describe "DELETE /channels/:id when not logged in" do
    it "does nothing and redirects to root" do
      channel = create_channel

      expect {
        delete channel_path(channel)
      }.not_to change(Channel, :count)

      expect(response).to redirect_to(root_path)
    end
  end
end
