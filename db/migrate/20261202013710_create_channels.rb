class CreateChannels < ActiveRecord::Migration[8.0]
  def change
    create_table :channels do |t|
      t.string :name
      t.float :radius
      t.integer :default_ttl_minutes
      t.datetime :expires_at

      t.float :ecef_x
      t.float :ecef_y
      t.float :ecef_z

      t.references :user, null: false, foreign_key: true

      t.timestamps
    end

    add_reference :messages, :channel, foreign_key: true
  end
end
