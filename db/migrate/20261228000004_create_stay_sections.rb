class CreateStaySections < ActiveRecord::Migration[8.1]
  def up
    add_column :properties, :guide_token, :string
    select_values("SELECT id FROM properties").each do |id|
      connection.execute "UPDATE properties SET guide_token = #{connection.quote(SecureRandom.base58(32))} WHERE id = #{Integer(id)}"
    end
    change_column_null :properties, :guide_token, false
    add_index :properties, :guide_token, unique: true

    create_table :stay_sections do |t|
      t.references :property, null: false, foreign_key: true
      t.string :title_es, null: false
      t.text :body_es, null: false
      t.string :title_pt
      t.text :body_pt
      t.string :title_en
      t.text :body_en
      t.string :link_url
      t.integer :position, null: false, default: 0
      t.boolean :published, null: false, default: true
      t.timestamps
    end
  end

  def down
    drop_table :stay_sections
    remove_index :properties, :guide_token
    remove_column :properties, :guide_token
  end
end
