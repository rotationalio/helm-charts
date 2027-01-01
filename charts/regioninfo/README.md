# Region-Info

Creates a region-info config map that can be used to populate region information for compliance and provenance information into pods being deployed.

This can either be used as a dependency in another chart or can be deployed as a standalone chart for inclusion into other pods.

The chart does not change a ConfigMap of the same name that the release did not create. One that the release created is updated on upgrade and removed on uninstall.

Versions 1.2.0 and earlier delete the ConfigMap they created on the next `helm upgrade`. Upgrading to 1.2.1 keeps it, or creates it again if it is already gone.
