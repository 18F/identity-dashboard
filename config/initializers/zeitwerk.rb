# This allows us to use the acronym as we'd like in filenames witout
# worrying about how it affects variable names in the code itself.
Rails.autoloaders.main.inflector.inflect('csv' => 'CSV')
