class CreateSpecies < ActiveRecord::Migration[8.1]
  def change
    create_table :species do |t|
      t.string :name
      t.string :name_ja
      t.json :types
      t.string :image_url

      t.timestamps
    end
  end
end
