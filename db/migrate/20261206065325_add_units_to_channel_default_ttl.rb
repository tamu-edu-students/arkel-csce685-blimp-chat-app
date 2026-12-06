class AddUnitsToChannelDefaultTtl < ActiveRecord::Migration[8.0]
  def up
    rename_column :channels, :default_ttl_minutes, :default_ttl
    change_column :channels, :default_ttl, :float
    add_column :channels, :default_ttl_units, :integer, default: 1, null: false
  end

  def down
    Channel.update("default_ttl = default_ttl * default_ttl_units")
    change_column :channels, :default_ttl, :integer
    rename_column :channels, :default_ttl, :default_ttl_minutes
    remove_column :channels, :default_ttl_units
  end
end
