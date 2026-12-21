"""Désactiver Nanite seulement sur les modèles dont un emplacement est translucide."""
import unreal as ue

reg = ue.AssetRegistryHelpers.get_asset_registry()
reg.wait_for_completion()
objets = {'chemistry_set_beaker_large', 'old_military_compressor_2k', 'plastic_broom_2k',
          'plastic_crate_02_2k', 'security_camera_01_2k', 'security_light_glass', 'street_lamp_01_2k'}
for a in reg.get_assets_by_path('/Game/ZMB/Environnement', recursive=True):
    nom = str(a.asset_name)
    if nom in objets and str(a.asset_class_path.asset_name) == 'StaticMesh':
        mesh = a.get_asset()
        settings = mesh.get_editor_property('nanite_settings')
        if settings.get_editor_property('enabled'):
            settings.set_editor_property('enabled', False)
            mesh.set_editor_property('nanite_settings', settings)
            ue.ZEditorOutils.attendre_compilation(True)
            if not ue.EditorAssetLibrary.save_loaded_asset(mesh, False):
                raise RuntimeError(nom)
        ue.log('SURFACE_OK ' + nom)
    if nom in ('Trunk', 'M_TreeAtlas') and '/Vegetation/sapin/' in str(a.package_name):
        m = a.get_asset().get_base_material()
        if m and isinstance(m, ue.Material) and m.get_path_name().startswith('/Game/ZMB/'):
            m.set_editor_property('used_with_instanced_static_meshes', True)
            ue.EditorAssetLibrary.save_loaded_asset(m)
ue.ZEditorOutils.attendre_compilation(True)
